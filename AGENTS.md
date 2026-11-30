# CampusCare Agent Guide

This file provides project context and working rules for AI coding agents and human contributors.

## Read before changing code

1. Read `documentation/PROJECT_STATUS.md`.
2. Read `documentation/ARCHITECTURE.md` and `documentation/DATA_MODEL.md`.
3. Review `documentation/DECISIONS.md` for choices that should remain consistent.
4. Check `git status` and preserve unrelated user changes.

## Project boundaries

- `accounts` owns the custom user and role definitions.
- `facilities` owns buildings, facilities, and service categories.
- `maintenance` owns requests, assignments, attachments, and status history.
- `notifications` owns user notifications.
- `reports` will query operational data unless a stored reporting model becomes necessary.
- Flutter is the Android client for Requesters and Technicians.
- Django Templates and Bootstrap will provide the Maintenance Administrator web interface.

## Required engineering practices

- Keep secrets in environment variables. Never print or commit `.env` values.
- Use `settings.AUTH_USER_MODEL` for user relationships.
- Enforce role permissions on the server. UI visibility alone is insufficient.
- Preserve request, assignment, and status history.
- Validate uploaded file type and size before production use.
- Generate migrations after model changes and review them before applying them.
- Never reset or delete a database as a routine troubleshooting step.
- Avoid editing generated migration files after they have been applied.
- Add focused tests when implementing business behavior or fixing regressions.
- Report only checks and tests that were actually executed.

## Verification commands

Run from `backend` using the virtual environment:

```powershell
.\venv\Scripts\python.exe manage.py check
.\venv\Scripts\python.exe manage.py makemigrations --check --dry-run
.\venv\Scripts\python.exe manage.py test
```

Run from `mobile`:

```powershell
flutter analyze
flutter test
```

## Documentation upkeep

Update these files when relevant:

- `CHANGELOG.md` for user-visible or project-level changes
- `documentation/DEVELOPMENT_LOG.md` for verified development milestones
- `documentation/PROJECT_STATUS.md` when completion status changes
- `documentation/DECISIONS.md` when an architectural choice is made
- `documentation/DATA_MODEL.md` when domain relationships change
