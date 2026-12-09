from django.contrib import admin

from .models import Assignment, Attachment, MaintenanceRequest, StatusHistory


class AssignmentInline(admin.TabularInline):
    model = Assignment
    extra = 0


class AttachmentInline(admin.TabularInline):
    model = Attachment
    extra = 0


class StatusHistoryInline(admin.TabularInline):
    model = StatusHistory
    extra = 0
    readonly_fields = ("changed_at",)


@admin.register(MaintenanceRequest)
class MaintenanceRequestAdmin(admin.ModelAdmin):
    list_display = (
        "reference_number",
        "title",
        "requester",
        "facility",
        "priority",
        "status",
        "created_at",
    )
    list_filter = ("status", "priority", "category", "facility__building")
    search_fields = ("reference_number", "title", "description", "requester__username")
    readonly_fields = ("reference_number", "created_at", "updated_at")
    inlines = (AssignmentInline, AttachmentInline, StatusHistoryInline)

    def has_delete_permission(self, request, obj=None):
        return False


@admin.register(Assignment)
class AssignmentAdmin(admin.ModelAdmin):
    list_display = ("request", "technician", "assigned_by", "assigned_at", "is_active")
    list_filter = ("is_active", "assigned_at")
    search_fields = ("request__reference_number", "technician__username")


@admin.register(Attachment)
class AttachmentAdmin(admin.ModelAdmin):
    list_display = ("request", "attachment_type", "uploaded_by", "uploaded_at")
    list_filter = ("attachment_type",)
    search_fields = ("request__reference_number", "caption")


@admin.register(StatusHistory)
class StatusHistoryAdmin(admin.ModelAdmin):
    list_display = ("request", "previous_status", "new_status", "changed_by", "changed_at")
    list_filter = ("new_status",)
    search_fields = ("request__reference_number", "notes")
