from .models import Notification


def notify_assignment(assignment):
    item = assignment.request
    Notification.objects.create(
        recipient_id=assignment.technician_id,
        maintenance_request=item,
        notification_type=Notification.Type.ASSIGNMENT,
        title='New assignment',
        message=f'{item.reference_number}: {item.title}',
    )


def notify_status_change(item, actor_id):
    recipients = {item.requester_id}
    # Assignment already sends the technician a dedicated notification.
    if item.status != item.Status.ASSIGNED:
        recipients.update(item.assignments.filter(is_active=True).values_list('technician_id', flat=True))
    recipients.discard(actor_id)
    Notification.objects.bulk_create([
        Notification(
            recipient_id=recipient_id,
            maintenance_request=item,
            notification_type=Notification.Type.STATUS_CHANGE,
            title=f'Request {item.get_status_display().lower()}',
            message=f'{item.reference_number}: {item.title}',
        )
        for recipient_id in recipients
    ])
