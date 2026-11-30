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

1. Add the shared Django template structure and Bootstrap.
2. Implement dashboard summaries and request queues.
3. Implement facility, category, user, and technician management.
4. Implement assignment and status workflows.
5. Add responsive and accessibility checks.

## Part 7 — Flutter Android application

1. Replace the generated counter application.
2. Add environment-aware API configuration.
3. Implement authentication and secure token storage.
4. Implement Requester submission and tracking.
5. Implement Technician assignments and work updates.
6. Add attachment capture, notifications, and widget tests.

## Part 8 — Integration and final verification

1. Test complete role workflows.
2. Verify permissions and invalid transitions.
3. Test uploads, failures, and reconnection behavior.
4. Prepare demonstration data and academic documentation.
5. Complete deployment and backup procedures.
