# Data Model

## Relationships

```text
User ──< MaintenanceRequest >── Facility >── Building
                     │
                     ├── ServiceCategory
                     ├──< Assignment >── User (Technician)
                     ├──< Attachment
                     ├──< StatusHistory
                     └──< Notification >── User (Recipient)
```

## Accounts

### User

Extends Django's `AbstractUser` and preserves Django authentication behavior.

Additional fields include role, institutional ID, department, and phone number. Supported roles are Requester, Maintenance Administrator, and Technician. Superusers default to the Maintenance Administrator role.

An account can have one optional `ProfilePhoto` record. It stores a normalized JPEG of up to 512 pixels on either side. Replacing the photo updates that record, and deleting the account removes it.

## Facilities

### Building

Represents a campus building with a unique code, name, address, and active state.

### Facility

Represents a room, office, laboratory, corridor, or other maintainable location. Facility codes are unique within each building.

### ServiceCategory

Classifies work such as electrical, plumbing, air conditioning, carpentry, or cleaning.

## Maintenance

### MaintenanceRequest

Stores the requester, location, category, title, description, priority, status, preferred schedule, lifecycle timestamps, and generated reference number.

An optional submission UUID is unique for each requester when supplied by a client. It identifies the same request across submission retries.

### Assignment

Records which technician was assigned, who assigned them, assignment notes, acceptance and completion timestamps, and whether the assignment is current. A database constraint permits only one active assignment for each request.

### Attachment

Stores a file uploaded for a request, its uploader, type, caption, and upload timestamp. Files are stored below `media/maintenance_requests/<reference>/`.

An optional upload UUID is unique within a request and uploader. It identifies the same stored attachment across upload retries.

### StatusHistory

Records previous and new status values, the user who made the change, notes, and the change time.

Status changes made through the workflow service update the request and create this record atomically.

## Notifications

### Notification

Stores a recipient, optional related maintenance request, notification type, title, message, read state, and timestamps.

## Deletion behavior

- Users, facilities, and categories referenced by historical maintenance data use protected deletion.
- Deleting a maintenance request removes its dependent assignments, attachments, status history, and notifications.
- User notifications are removed when their recipient is removed.

Production user deletion should normally use account deactivation so historical identities remain available.
