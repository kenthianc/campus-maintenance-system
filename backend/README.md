# CampusCare Backend

The backend provides the CampusCare domain model, Django Admin, future web interface, and REST API.

The Maintenance Administrator interface starts at `/dashboard/`. Use a seeded administrator account to sign in through Django's `/admin/login/` page.

## Applications

- `accounts` for users and roles
- `facilities` for campus locations and service categories
- `maintenance` for service request workflows
- `notifications` for user notifications
- `reports` for future dashboards and reporting queries

## Local commands

```powershell
.\venv\Scripts\python.exe manage.py check
.\venv\Scripts\python.exe manage.py makemigrations --check --dry-run
.\venv\Scripts\python.exe manage.py migrate --plan
.\venv\Scripts\python.exe manage.py test
```

Initial migrations are applied. See the repository [development setup](../documentation/DEVELOPMENT_SETUP.md) and [project status](../documentation/PROJECT_STATUS.md).

## Development data

The initial migrations have been applied. A deterministic development dataset can be created or refreshed with:

```powershell
.\venv\Scripts\python.exe manage.py seed_demo_data
```

The command requires `CAMPUSCARE_DEMO_PASSWORD` in `backend/.env`. It updates the same seed records on repeated runs rather than creating duplicates.
