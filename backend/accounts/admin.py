from django.contrib import admin
from django.contrib.auth.admin import UserAdmin
from django.urls import reverse
from django.utils.html import format_html

from .models import User


@admin.register(User)
class CampusCareUserAdmin(UserAdmin):
    list_display = ("username", "profile_picture", "get_full_name", "role", "department", "is_active")
    readonly_fields = (*UserAdmin.readonly_fields, "profile_picture")
    list_filter = ("role", "is_active", "is_staff")
    search_fields = ("username", "first_name", "last_name", "email", "institutional_id")
    fieldsets = UserAdmin.fieldsets + (
        (
            "CampusCare profile",
            {"fields": ("role", "institutional_id", "department", "phone_number", "profile_picture")},
        ),
    )
    add_fieldsets = UserAdmin.add_fieldsets + (
        (
            "CampusCare profile",
            {"fields": ("role", "institutional_id", "department", "phone_number")},
        ),
    )

    def get_queryset(self, request):
        return super().get_queryset(request).select_related("profile_photo").defer("profile_photo__jpeg")

    @admin.display(description="Profile photo")
    def profile_picture(self, user):
        if not user or user.role not in (User.Role.REQUESTER, User.Role.TECHNICIAN):
            return None
        if hasattr(user, "profile_photo"):
            return format_html(
                '<img src="{}" width="36" height="36" loading="lazy" alt="Profile photo" '
                'style="border-radius:50%;object-fit:cover">',
                reverse("admin-profile-photo", args=[user.pk]),
            )
        return f"{user.first_name[:1]}{user.last_name[:1]}".upper() or user.get_username()[:1].upper()
