import uuid

from django.conf import settings
from django.core.exceptions import ValidationError
from django.db import models
from django.db.models import Q


def generate_reference_number():
    return f"CC-{uuid.uuid4().hex[:10].upper()}"


def request_attachment_path(instance, filename):
    extension = filename.rsplit('.', 1)[-1].lower()
    return f"maintenance_requests/{instance.request.reference_number}/{uuid.uuid4().hex}.{extension}"


class MaintenanceRequest(models.Model):
    class Priority(models.TextChoices):
        LOW = "low", "Low"
        MEDIUM = "medium", "Medium"
        HIGH = "high", "High"
        URGENT = "urgent", "Urgent"

    class Status(models.TextChoices):
        SUBMITTED = "submitted", "Submitted"
        UNDER_REVIEW = "under_review", "Under review"
        ASSIGNED = "assigned", "Assigned"
        IN_PROGRESS = "in_progress", "In progress"
        ON_HOLD = "on_hold", "On hold"
        RESOLVED = "resolved", "Resolved"
        CLOSED = "closed", "Closed"
        CANCELLED = "cancelled", "Cancelled"

    reference_number = models.CharField(
        max_length=13,
        unique=True,
        default=generate_reference_number,
        editable=False,
    )
    requester = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.PROTECT,
        related_name="maintenance_requests",
    )
    facility = models.ForeignKey(
        "facilities.Facility",
        on_delete=models.PROTECT,
        related_name="maintenance_requests",
    )
    category = models.ForeignKey(
        "facilities.ServiceCategory",
        on_delete=models.PROTECT,
        related_name="maintenance_requests",
    )
    title = models.CharField(max_length=200)
    description = models.TextField()
    priority = models.CharField(max_length=10, choices=Priority.choices, default=Priority.MEDIUM)
    status = models.CharField(max_length=20, choices=Status.choices, default=Status.SUBMITTED)
    preferred_schedule = models.DateTimeField(null=True, blank=True)
    resolved_at = models.DateTimeField(null=True, blank=True)
    closed_at = models.DateTimeField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)
    submission_key = models.UUIDField(null=True, blank=True, editable=False)

    class Meta:
        ordering = ("-created_at",)
        constraints = [
            models.UniqueConstraint(fields=("requester", "submission_key"), name="unique_request_submission_key"),
        ]
        indexes = [
            models.Index(fields=("-created_at",), name="maintenance_recent_idx"),
            models.Index(fields=("status", "-created_at")),
            models.Index(fields=("priority", "-created_at")),
        ]

    def __str__(self):
        return f"{self.reference_number} - {self.title}"


class Assignment(models.Model):
    request = models.ForeignKey(
        MaintenanceRequest,
        on_delete=models.CASCADE,
        related_name="assignments",
    )
    technician = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.PROTECT,
        related_name="technician_assignments",
    )
    assigned_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.PROTECT,
        related_name="assignments_created",
    )
    notes = models.TextField(blank=True)
    assigned_at = models.DateTimeField(auto_now_add=True)
    accepted_at = models.DateTimeField(null=True, blank=True)
    completed_at = models.DateTimeField(null=True, blank=True)
    is_active = models.BooleanField(default=True)

    class Meta:
        ordering = ("-assigned_at",)
        constraints = [
            models.UniqueConstraint(
                fields=("request",),
                condition=Q(is_active=True),
                name="unique_active_assignment_per_request",
            )
        ]

    def clean(self):
        super().clean()
        if self.technician_id and self.technician.role != self.technician.Role.TECHNICIAN:
            raise ValidationError({"technician": "The selected user must have the Technician role."})
        if self.assigned_by_id and self.assigned_by.role != self.assigned_by.Role.MAINTENANCE_ADMINISTRATOR:
            raise ValidationError(
                {"assigned_by": "Assignments must be created by a Maintenance Administrator."}
            )

    def __str__(self):
        return f"{self.request.reference_number} assigned to {self.technician}"


class Attachment(models.Model):
    class Type(models.TextChoices):
        PHOTO = "photo", "Photo"
        DOCUMENT = "document", "Document"

    request = models.ForeignKey(
        MaintenanceRequest,
        on_delete=models.CASCADE,
        related_name="attachments",
    )
    uploaded_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.PROTECT,
        related_name="maintenance_attachments",
    )
    file = models.FileField(upload_to=request_attachment_path)
    attachment_type = models.CharField(max_length=20, choices=Type.choices, default=Type.PHOTO)
    caption = models.CharField(max_length=255, blank=True)
    uploaded_at = models.DateTimeField(auto_now_add=True)
    upload_key = models.UUIDField(null=True, blank=True, editable=False)

    class Meta:
        ordering = ("uploaded_at",)
        constraints = [
            models.UniqueConstraint(fields=("request", "uploaded_by", "upload_key"), name="unique_attachment_upload_key"),
        ]

    def __str__(self):
        return f"Attachment for {self.request.reference_number}"


class StatusHistory(models.Model):
    request = models.ForeignKey(
        MaintenanceRequest,
        on_delete=models.CASCADE,
        related_name="status_history",
    )
    previous_status = models.CharField(
        max_length=20,
        choices=MaintenanceRequest.Status.choices,
        blank=True,
    )
    new_status = models.CharField(max_length=20, choices=MaintenanceRequest.Status.choices)
    changed_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.PROTECT,
        related_name="maintenance_status_changes",
    )
    notes = models.TextField(blank=True)
    changed_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ("changed_at",)
        verbose_name_plural = "status histories"

    def __str__(self):
        return f"{self.request.reference_number}: {self.get_new_status_display()}"
