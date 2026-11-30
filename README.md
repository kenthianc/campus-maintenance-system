# CampusCare

CampusCare is a campus facility maintenance and service request management system. It supports request submission, maintenance administration, technician assignment, status tracking, attachments, and user notifications.

## User roles

- **Requester** submits requests and tracks their progress.
- **Maintenance Administrator** reviews, prioritizes, assigns, and closes requests.
- **Technician** receives assignments and records work progress.

## Technology stack

- Django and Django REST Framework
- PostgreSQL
- Flutter and Dart for Android
- Django Templates and Bootstrap for the administrative web interface
- Git

## Repository structure

```text
backend/        Django project and domain applications
mobile/         Flutter application
documentation/ Project, architecture, setup, and development records
```

## Current status

The development environment and initial domain models are complete. Initial Django migration files have been generated and validated, but they have not been applied to PostgreSQL.

See [Project Status](documentation/PROJECT_STATUS.md) for completed work and [Roadmap](documentation/ROADMAP.md) for upcoming work.

## Quick start

Read [Development Setup](documentation/DEVELOPMENT_SETUP.md) before running the applications. Environment secrets belong in `backend/.env` and must never be committed.

## Documentation

The documentation index is available at [documentation/README.md](documentation/README.md).
