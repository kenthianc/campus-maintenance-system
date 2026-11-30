from django.core.exceptions import ValidationError as DjangoValidationError
from django.db import transaction
from django.http import FileResponse
from rest_framework import serializers, status
from rest_framework.decorators import action
from rest_framework.exceptions import PermissionDenied
from rest_framework.parsers import FormParser, MultiPartParser
from rest_framework.response import Response
from rest_framework.viewsets import ModelViewSet, ReadOnlyModelViewSet

from accounts.models import User

from .models import Assignment, Attachment, MaintenanceRequest, StatusHistory
from .serializers import (
    AssignmentSerializer, AttachmentSerializer, AttachmentUploadSerializer,
    MaintenanceRequestSerializer, StatusTransitionSerializer,
)
from .services import transition_request


class MaintenanceRequestViewSet(ModelViewSet):
    queryset = MaintenanceRequest.objects.none()
    serializer_class = MaintenanceRequestSerializer
    http_method_names = ('get', 'post', 'head', 'options')
    filterset_fields = ('status', 'priority', 'category', 'facility')

    def get_queryset(self):
        if getattr(self, 'swagger_fake_view', False):
            return self.queryset
        queryset = MaintenanceRequest.objects.select_related(
            'requester', 'facility', 'category'
        ).prefetch_related('status_history')
        user = self.request.user
        if user.role == User.Role.MAINTENANCE_ADMINISTRATOR:
            return queryset
        if user.role == User.Role.TECHNICIAN:
            return queryset.filter(assignments__technician=user, assignments__is_active=True)
        return queryset.filter(requester=user)

    def perform_create(self, serializer):
        if self.request.user.role != User.Role.REQUESTER:
            raise PermissionDenied('Only Requesters can submit maintenance requests.')
        with transaction.atomic():
            request = serializer.save(requester=self.request.user)
            StatusHistory.objects.create(
                request=request,
                new_status=MaintenanceRequest.Status.SUBMITTED,
                changed_by=self.request.user,
            )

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
        maintenance_request = self.get_object()
        if request.method == 'GET':
            records = maintenance_request.attachments.all()
            return Response(AttachmentSerializer(records, many=True).data)
        if maintenance_request.status in {
            MaintenanceRequest.Status.CLOSED, MaintenanceRequest.Status.CANCELLED,
        }:
            raise serializers.ValidationError({'file': 'This request no longer accepts attachments.'})
        form = AttachmentUploadSerializer(data=request.data)
        form.is_valid(raise_exception=True)
        uploaded = form.validated_data['file']
        attachment = Attachment.objects.create(
            request=maintenance_request, uploaded_by=request.user,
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
            if maintenance_request.status == MaintenanceRequest.Status.UNDER_REVIEW:
                transition_request(maintenance_request, MaintenanceRequest.Status.ASSIGNED, request.user)
        return Response(self.get_serializer(assignment).data, status=status.HTTP_201_CREATED)
