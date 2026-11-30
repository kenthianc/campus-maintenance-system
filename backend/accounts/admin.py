from django.contrib import admin
from django.contrib.auth.admin import UserAdmin

from .models import User


@admin.register(User)
class CampusCareUserAdmin(UserAdmin):
    list_display = ("username", "get_full_name", "role", "department", "is_active")
    list_filter = ("role", "is_active", "is_staff")
    search_fields = ("username", "first_name", "last_name", "email", "institutional_id")
    fieldsets = UserAdmin.fieldsets + (
        (
            "CampusCare profile",
            {"fields": ("role", "institutional_id", "department", "phone_number")},
        ),
    )
    add_fieldsets = UserAdmin.add_fieldsets + (
        (
            "CampusCare profile",
            {"fields": ("role", "institutional_id", "department", "phone_number")},
        ),
    )
