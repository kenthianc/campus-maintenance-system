"""
URL configuration for config project.

The `urlpatterns` list routes URLs to views. For more information please see:
    https://docs.djangoproject.com/en/6.1/topics/http/urls/
Examples:
Function views
    1. Add an import:  from my_app import views
    2. Add a URL to urlpatterns:  path('', views.home, name='home')
Class-based views
    1. Add an import:  from other_app.views import Home
    2. Add a URL to urlpatterns:  path('', Home.as_view(), name='home')
Including another URLconf
    1. Import the include() function: from django.urls import include, path
    2. Add a URL to urlpatterns:  path('blog/', include('blog.urls'))
"""
from django.contrib import admin
from django.urls import include, path
from drf_spectacular.views import SpectacularAPIView, SpectacularSwaggerView
from rest_framework.routers import DefaultRouter
from rest_framework_simplejwt.views import TokenObtainPairView, TokenRefreshView

from accounts.views import (
    CurrentUserPhotoView, CurrentUserView, RequesterRegistrationView, administrator_profile_photo,
)
from facilities.views import BuildingViewSet, FacilityViewSet, ServiceCategoryViewSet
from maintenance.views import AssignmentViewSet, MaintenanceRequestViewSet
from maintenance import web
from notifications.views import NotificationViewSet

router = DefaultRouter()
router.register('buildings', BuildingViewSet)
router.register('facilities', FacilityViewSet)
router.register('categories', ServiceCategoryViewSet)
router.register('requests', MaintenanceRequestViewSet, basename='request')
router.register('assignments', AssignmentViewSet, basename='assignment')
router.register('notifications', NotificationViewSet, basename='notification')

urlpatterns = [
    path('', web.login_entry, name='web-login-entry'),
    path('login/', web.WebLoginView.as_view(), name='web-login'),
    path('admin/', admin.site.urls),
    path('profile-photos/<int:user_id>/', administrator_profile_photo, name='admin-profile-photo'),
    path('dashboard/', web.dashboard, name='web-dashboard'),
    path('requests/', web.request_list, name='web-request-list'),
    path('requests/<int:pk>/', web.request_detail, name='web-request-detail'),
    path('requests/<int:pk>/assign/', web.assign_request, name='web-request-assign'),
    path('requests/<int:pk>/status/', web.change_status, name='web-request-status'),
    path(
        'requests/<int:pk>/attachments/<int:attachment_id>/download/',
        web.download_attachment,
        name='web-request-attachment-download',
    ),
    path('logout/', web.logout_view, name='web-logout'),
    path('api/auth/token/', TokenObtainPairView.as_view(), name='token_obtain_pair'),
    path('api/auth/register/', RequesterRegistrationView.as_view(), name='requester-register'),
    path('api/auth/token/refresh/', TokenRefreshView.as_view(), name='token_refresh'),
    path('api/me/', CurrentUserView.as_view(), name='current_user'),
    path('api/me/photo/', CurrentUserPhotoView.as_view(), name='current-user-photo'),
    path('api/schema/', SpectacularAPIView.as_view(), name='schema'),
    path('api/docs/', SpectacularSwaggerView.as_view(url_name='schema'), name='swagger-ui'),
    path('api/', include(router.urls)),
]
