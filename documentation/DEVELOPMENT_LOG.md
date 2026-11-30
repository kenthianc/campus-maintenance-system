# Development Log

## 2026-11-30 — Environment assessment

- Inspected the Django, PostgreSQL, Flutter, and Git environments.
- Verified Python 3.14.7 and Django 5.2.19.
- Verified the Django dependency set with `pip check`.
- Verified Django could connect to PostgreSQL 19 on the configured local port.
- Confirmed the database contained zero tables and no migration history.
- Verified Flutter 3.50.1 and Dart 3.14.0.
- Confirmed the workspace was not initially a Git repository.

## 2026-11-30 — Environment completion

- Added repository ignore rules.
- Moved the existing Django secret key into `backend/.env` without exposing it.
- Added `backend/.env.example` with placeholder values.
- Corrected the development email backend setting.
- Initialized Git on `main`.
- Created commit `f66c34c chore: initialize CampusCare project`.
- Repaired the standalone pgAdmin installation and restored local server registrations.
- Ran `flutter analyze` successfully.
- Ran the existing Flutter counter widget test successfully.
- Ran Django test discovery, which found zero tests.

## 2026-11-30 — Initial domain model

- Implemented the custom user model and three roles.
- Implemented buildings, facilities, and service categories.
- Implemented maintenance requests, assignments, attachments, and status history.
- Implemented user notifications.
- Added Django Admin registrations.
- Generated four initial CampusCare migration files.
- Ran `manage.py check` successfully.
- Confirmed `makemigrations --check --dry-run` detected no missing migrations.
- Compiled every initial migration to PostgreSQL SQL successfully.
- Reviewed the migration plan without applying it.
- Confirmed the database still contained zero tables.
- Created commit `ba66341 feat: add CampusCare domain models`.

## Known limitations

- Initial migrations have not been applied.
- No backend application tests exist yet.
- The Flutter application is still the generated counter sample.
- Authentication endpoints and role permission classes are pending.
- Upload validation and notification delivery behavior are pending.
