from django.core.exceptions import ValidationError
from django.db import transaction
from django.utils import timezone
from notifications.services import notify_status_change

from .models import MaintenanceRequest, StatusHistory


STATUS_TRANSITIONS = {
    MaintenanceRequest.Status.SUBMITTED: {
        MaintenanceRequest.Status.UNDER_REVIEW,
        MaintenanceRequest.Status.CANCELLED,
    },
    MaintenanceRequest.Status.UNDER_REVIEW: {
        MaintenanceRequest.Status.ASSIGNED,
        MaintenanceRequest.Status.ON_HOLD,
        MaintenanceRequest.Status.CANCELLED,
    },
    MaintenanceRequest.Status.ASSIGNED: {
        MaintenanceRequest.Status.IN_PROGRESS,
        MaintenanceRequest.Status.ON_HOLD,
        MaintenanceRequest.Status.CANCELLED,
    },
    MaintenanceRequest.Status.IN_PROGRESS: {
        MaintenanceRequest.Status.ON_HOLD,
        MaintenanceRequest.Status.RESOLVED,
    },
    MaintenanceRequest.Status.ON_HOLD: {
        MaintenanceRequest.Status.UNDER_REVIEW,
        MaintenanceRequest.Status.ASSIGNED,
        MaintenanceRequest.Status.IN_PROGRESS,
        MaintenanceRequest.Status.CANCELLED,
    },
    MaintenanceRequest.Status.RESOLVED: {
        MaintenanceRequest.Status.IN_PROGRESS,
        MaintenanceRequest.Status.CLOSED,
    },
    MaintenanceRequest.Status.CLOSED: set(),
    MaintenanceRequest.Status.CANCELLED: set(),
}


def can_transition(current_status, new_status):
    return new_status in STATUS_TRANSITIONS.get(current_status, set())


@transaction.atomic
def transition_request(request, new_status, changed_by, notes=""):
    if new_status not in MaintenanceRequest.Status.values:
        raise ValidationError({"status": "Unknown maintenance request status."})

    locked_request = MaintenanceRequest.objects.select_for_update().get(pk=request.pk)
    previous_status = locked_request.status

    if not can_transition(previous_status, new_status):
        previous_label = MaintenanceRequest.Status(previous_status).label
        new_label = MaintenanceRequest.Status(new_status).label
        raise ValidationError(
            {"status": f"A request cannot move from {previous_label} to {new_label}."}
        )

    now = timezone.now()
    locked_request.status = new_status
    update_fields = ["status", "updated_at"]

    if new_status == MaintenanceRequest.Status.RESOLVED:
        locked_request.resolved_at = now
        update_fields.append("resolved_at")
    elif previous_status == MaintenanceRequest.Status.RESOLVED:
        locked_request.resolved_at = None
        update_fields.append("resolved_at")

    if new_status == MaintenanceRequest.Status.CLOSED:
        locked_request.closed_at = now
        update_fields.append("closed_at")

    locked_request.save(update_fields=update_fields)
    StatusHistory.objects.create(
        request=locked_request,
        previous_status=previous_status,
        new_status=new_status,
        changed_by=changed_by,
        notes=notes,
    )
    notify_status_change(locked_request, changed_by.pk)
    return locked_request
