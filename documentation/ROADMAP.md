# Roadmap

## Part 3 — Development environment setup

Status: complete

- Backend and mobile project structure
- Python and Flutter environments
- PostgreSQL connectivity
- Git initialization and secret protection
- Initial verification commands
- Maintained project documentation

## Part 4 — Database and backend foundation

Status: complete

- Initial migrations reviewed and applied
- Maintenance Administrator superuser created
- Realistic idempotent development data added
- Model and workflow tests added
- Request status-transition rules implemented

## Part 5 — REST API and authentication

Status: core scope complete

- Django REST Framework and JWT settings configured
- Login, refresh, and current-user endpoints implemented
- Request, assignment, facility catalog, and notification endpoints implemented
- Role-scoped access, filtering, pagination, and schema documentation added
- API integration tests added

File upload and administrator management endpoints remain for the next implementation stage.

## Part 6 — Maintenance Administrator web interface

Status: core request workflow complete

- Shared Django templates and Bootstrap layout added
- Dashboard summaries and searchable request queue added
- Request detail, technician assignment, and status forms added
- Login and Maintenance Administrator access enforced

Facility, category, and user management remain available through Django Admin. Dedicated pages and broader responsive checks remain for a later iteration.

## Part 7 — Flutter Android application

Status: in progress

- Replaced the generated counter application.
- Added configurable API URL, sign-in, token refresh, and secure token storage.
- Added Requester submission, tracking, and role-scoped request lists.

Technician work updates, attachments, notifications, and broader widget coverage remain pending.

## Part 8 — Integration and final verification

Status: verification in progress

- Backend role workflow, permission, invalid transition, upload, and download tests passed.
- Flutter analysis and widget test passed.
- Demonstration and database backup instructions documented.

The interactive Android workflow, mobile reconnection behavior, Technician work update screen, notification delivery, and production hosting verification remain pending.
