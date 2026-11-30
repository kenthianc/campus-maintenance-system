# Testing

## Backend checks

```powershell
cd backend
.\venv\Scripts\python.exe manage.py check
.\venv\Scripts\python.exe manage.py makemigrations --check --dry-run
.\venv\Scripts\python.exe manage.py test
```

`manage.py check` validates Django configuration and registered models. The migration check detects model changes that lack migration files. The test command runs application tests and may create a temporary test database when database tests exist.

## Migration inspection

```powershell
python manage.py migrate --plan
python manage.py sqlmigrate accounts 0001
python manage.py sqlmigrate facilities 0001
python manage.py sqlmigrate maintenance 0001
python manage.py sqlmigrate notifications 0001
```

These commands inspect migration behavior without applying the migration plan.

## Flutter checks

```powershell
cd mobile
flutter analyze
flutter test
```

## Required future coverage

- Role-based permissions for every endpoint and web action
- Request creation and ownership
- Valid and invalid status transitions
- Technician assignment and reassignment
- One-active-assignment constraint
- Attachment validation
- Notification read state
- API authentication and token refresh
- Flutter authentication, request submission, and technician workflows

Record the exact commands and outcomes in `DEVELOPMENT_LOG.md` when completing a milestone.

## Current backend coverage

Seven tests currently verify:

- superusers receive the Maintenance Administrator role
- valid request transitions update status and create history
- invalid transitions preserve the existing state
- resolving a request records its timestamp
- reopening a resolved request clears that timestamp
- assignments require a Technician
- the database rejects multiple active assignments for one request
