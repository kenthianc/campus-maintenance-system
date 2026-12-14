from django.core.exceptions import ValidationError as DjangoValidationError
from django.db import transaction
from django.http import FileResponse
from django.shortcuts import get_object_or_404
from rest_framework import serializers, status
from rest_framework.decorators import action
from rest_framework.exceptions import PermissionDenied
from rest_framework.parsers import FormParser, MultiPartParser
from rest_framework.response import Response
from rest_framework.viewsets import ModelViewSet, ReadOnlyModelViewSet

from accounts.models import User
from notifications.services import notify_assignment

from .models import Assignment, Attachment, MaintenanceRequest, StatusHistory
from .serializers import (
    AssignmentSerializer, AttachmentSerializer, AttachmentUploadSerializer,
    MaintenanceRequestDetailSerializer, MaintenanceRequestSerializer,
    MaintenanceRequestSummarySerializer, StatusTransitionSerializer,
)
from .services import transition_request


def idempotency_key(request):
    value = request.headers.get('Idempotency-Key')
    if value is None:
        return None
    try:
        return serializers.UUIDField().run_validation(value)
    except serializers.ValidationError as error:
        raise serializers.ValidationError({'idempotency_key': error.detail}) from error


class MaintenanceRequestViewSet(ModelViewSet):
    queryset = MaintenanceRequest.objects.none()
    serializer_class = MaintenanceRequestSerializer
    http_method_names = ('get', 'post', 'head', 'options')
    filterset_fields = ('status', 'priority', 'category', 'facility')

    def use_summary(self):
        return getattr(self, 'action', None) == 'list' and self.request.query_params.get('summary') == '1'

    def get_serializer_class(self):
        if self.use_summary():
            return MaintenanceRequestSummarySerializer
        if self.action in ('retrieve', 'transition'):
            return MaintenanceRequestDetailSerializer
        return super().get_serializer_class()

    def get_queryset(self):
        if getattr(self, 'swagger_fake_view', False):
            return self.queryset
        if self.use_summary():
            queryset = MaintenanceRequest.objects.only(
                'id', 'reference_number', 'title', 'status', 'priority',
            ).order_by('-created_at', '-pk')
        else:
            queryset = MaintenanceRequest.objects.select_related(
                'requester', 'facility', 'category'
            ).prefetch_related('status_history')
            if self.action == 'retrieve':
                queryset = queryset.select_related('facility__building').prefetch_related('attachments')
        user = self.request.user
        if user.role == User.Role.MAINTENANCE_ADMINISTRATOR:
            return queryset
        if user.role == User.Role.TECHNICIAN:
            return queryset.filter(assignments__technician=user, assignments__is_active=True)
        return queryset.filter(requester=user)

    @transaction.atomic
    def create(self, request, *args, **kwargs):
        if request.user.role != User.Role.REQUESTER:
            raise PermissionDenied('Only Requesters can submit maintenance requests.')
        key = idempotency_key(request)
        if key is not None:
            # Serialize retries for this requester, including the first insert.
            User.objects.select_for_update().only('pk').get(pk=request.user.pk)
            existing = MaintenanceRequest.objects.filter(requester=request.user, submission_key=key).first()
            if existing:
                return Response(self.get_serializer(existing).data)
        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        item = serializer.save(requester=request.user, submission_key=key)
        StatusHistory.objects.create(
            request=item,
            new_status=MaintenanceRequest.Status.SUBMITTED,
            changed_by=request.user,
        )
        return Response(serializer.data, status=status.HTTP_201_CREATED)

    @action(detail=True, methods=('post',))
    def transition(self, request, pk=None):
        maintenance_request = self.get_object()
        data = StatusTransitionSerializer(data=request.data)
        data.is_valid(raise_exception=True)
        user = request.user
        new_status = data.validated_data['status']
        if user.role == User.Role.REQUESTER:
            allowed = maintenance_request.requester_id == user.pk and new_status == MaintenanceRequest.Status.CANCELLED
        elif user.role == User.Role.TECHNICIAN:
            allowed = new_status in {
                MaintenanceRequest.Status.IN_PROGRESS,
                MaintenanceRequest.Status.ON_HOLD,
                MaintenanceRequest.Status.RESOLVED,
            }
        else:
            allowed = user.role == User.Role.MAINTENANCE_ADMINISTRATOR
        if not allowed:
            raise PermissionDenied('This role cannot make the requested status change.')
        try:
            updated = transition_request(
                maintenance_request, new_status, user, data.validated_data.get('notes', '')
            )
        except DjangoValidationError as error:
            raise serializers.ValidationError(error.message_dict) from error
        return Response(self.get_serializer(updated).data)

    @action(detail=True, methods=('get', 'post'), parser_classes=(MultiPartParser, FormParser))
    def attachments(self, request, pk=None):
        if request.method == 'GET':
            records = self.get_object().attachments.all()
            return Response(AttachmentSerializer(records, many=True).data)
        key = idempotency_key(request)
        with transaction.atomic():
            scoped = self.filter_queryset(self.get_queryset()).prefetch_related(None)
            maintenance_request = get_object_or_404(scoped.select_for_update(of=('self',)), pk=pk)
            self.check_object_permissions(request, maintenance_request)
            if key is not None:
                existing = maintenance_request.attachments.filter(uploaded_by=request.user, upload_key=key).first()
                if existing:
                    return Response(AttachmentSerializer(existing).data)
            if maintenance_request.status in {
                MaintenanceRequest.Status.CLOSED, MaintenanceRequest.Status.CANCELLED,
            }:
                raise serializers.ValidationError({'file': 'This request no longer accepts attachments.'})
            form = AttachmentUploadSerializer(data=request.data)
            form.is_valid(raise_exception=True)
            uploaded = form.validated_data['file']
            attachment = Attachment.objects.create(
                request=maintenance_request, uploaded_by=request.user, upload_key=key,
                file=uploaded, caption=form.validated_data.get('caption', ''),
                attachment_type=Attachment.Type.DOCUMENT if uploaded.name.lower().endswith('.pdf') else Attachment.Type.PHOTO,
            )
        return Response(AttachmentSerializer(attachment).data, status=status.HTTP_201_CREATED)

    @action(detail=True, methods=('get',), url_path=r'attachments/(?P<attachment_id>\d+)/download')
    def download_attachment(self, request, pk=None, attachment_id=None):
        maintenance_request = self.get_object()
        attachment = maintenance_request.attachments.filter(pk=attachment_id).first()
        if attachment is None:
            from rest_framework.exceptions import NotFound
            raise NotFound()
        return FileResponse(attachment.file.open('rb'), as_attachment=True)


class AssignmentViewSet(ReadOnlyModelViewSet):
    queryset = Assignment.objects.none()
    serializer_class = AssignmentSerializer
    filterset_fields = ('is_active', 'technician')

    def get_queryset(self):
        if getattr(self, 'swagger_fake_view', False):
            return self.queryset
        queryset = Assignment.objects.select_related('request', 'technician', 'assigned_by')
        user = self.request.user
        if user.role == User.Role.MAINTENANCE_ADMINISTRATOR:
            return queryset
        if user.role == User.Role.TECHNICIAN:
            return queryset.filter(technician=user)
        return queryset.none()

    @action(detail=False, methods=('post',), url_path='assign')
    def assign(self, request):
        if request.user.role != User.Role.MAINTENANCE_ADMINISTRATOR:
            raise PermissionDenied('Only Maintenance Administrators can assign technicians.')
        data = self.get_serializer(data=request.data)
        data.is_valid(raise_exception=True)
        with transaction.atomic():
            maintenance_request = MaintenanceRequest.objects.select_for_update().get(
                pk=data.validated_data['request'].pk
            )
            if maintenance_request.status not in {
                MaintenanceRequest.Status.UNDER_REVIEW,
                MaintenanceRequest.Status.ASSIGNED,
                MaintenanceRequest.Status.ON_HOLD,
            }:
                raise serializers.ValidationError({'request': 'This request cannot be assigned in its current status.'})
            Assignment.objects.filter(request=maintenance_request, is_active=True).update(is_active=False)
            assignment = data.save(assigned_by=request.user)
            notify_assignment(assignment)
            if maintenance_request.status == MaintenanceRequest.Status.UNDER_REVIEW:
                transition_request(maintenance_request, MaintenanceRequest.Status.ASSIGNED, request.user)
        return Response(self.get_serializer(assignment).data, status=status.HTTP_201_CREATED)
