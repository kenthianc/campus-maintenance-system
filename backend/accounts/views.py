from django.contrib.auth.decorators import login_required
from django.http import HttpResponse, HttpResponseForbidden
from django.shortcuts import get_object_or_404
from django.views.decorators.http import require_safe
from drf_spectacular.utils import OpenApiTypes, extend_schema
from rest_framework.generics import CreateAPIView, RetrieveAPIView
from rest_framework.parsers import MultiPartParser
from rest_framework.permissions import AllowAny, BasePermission, IsAuthenticated
from rest_framework.views import APIView

from .models import ProfilePhoto, User
from .serializers import ProfilePhotoUploadSerializer, RequesterRegistrationSerializer, UserSerializer


class RequesterRegistrationView(CreateAPIView):
    serializer_class = RequesterRegistrationSerializer
    authentication_classes = ()
    permission_classes = (AllowAny,)


class CurrentUserView(RetrieveAPIView):
    serializer_class = UserSerializer

    def get_object(self):
        return self.request.user


class CanManageProfilePhoto(BasePermission):
    def has_permission(self, request, view):
        return request.user.role in (User.Role.REQUESTER, User.Role.TECHNICIAN)


class CurrentUserPhotoView(APIView):
    permission_classes = (IsAuthenticated, CanManageProfilePhoto)
    parser_classes = (MultiPartParser,)

    @extend_schema(responses={(200, 'image/jpeg'): OpenApiTypes.BINARY})
    def get(self, request):
        photo = get_object_or_404(ProfilePhoto, user=request.user)
        return profile_photo_response(bytes(photo.jpeg))

    @extend_schema(
        request={'multipart/form-data': ProfilePhotoUploadSerializer},
        responses={(200, 'image/jpeg'): OpenApiTypes.BINARY},
    )
    def put(self, request):
        serializer = ProfilePhotoUploadSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        jpeg = serializer.validated_data['photo']
        ProfilePhoto.objects.update_or_create(user=request.user, defaults={'jpeg': jpeg})
        return profile_photo_response(jpeg)


@require_safe
@login_required
def administrator_profile_photo(request, user_id):
    viewer = request.user
    can_manage_users = viewer.is_staff and (
        viewer.has_perm('accounts.view_user') or viewer.has_perm('accounts.change_user')
    )
    if viewer.role != User.Role.MAINTENANCE_ADMINISTRATOR and not can_manage_users:
        return HttpResponseForbidden('Administrator access required.')
    photo = get_object_or_404(ProfilePhoto, user_id=user_id)
    return profile_photo_response(bytes(photo.jpeg))


def profile_photo_response(jpeg):
    return HttpResponse(jpeg, content_type='image/jpeg', headers={
        'Cache-Control': 'private, no-store',
        'X-Content-Type-Options': 'nosniff',
    })
