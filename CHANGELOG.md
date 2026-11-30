# Changelog

All notable CampusCare project changes are recorded here.

## Unreleased

### Added

- Project documentation and AI-assisted development guidance.
- Initial custom user model with Requester, Maintenance Administrator, and Technician roles.
- Building, facility, and service category models.
- Maintenance request, technician assignment, attachment, and status history models.
- Notification model.
- Django Admin registrations for the initial domain models.
- Initial migration files for `accounts`, `facilities`, `maintenance`, and `notifications`.

### Changed

- Django now reads its secret key from the local environment file.
- Django email uses the console backend during development.
- Flutter documentation now describes the CampusCare mobile client.

### Security

- Added repository ignore rules for secrets, virtual environments, local databases, build output, and logs.

## 2026-11-30

### Added

- Initialized the Git repository on `main`.
- Verified Django, PostgreSQL, Flutter, Dart, and the existing Flutter widget test.
- Repaired the standalone pgAdmin installation and restored local server registrations.
