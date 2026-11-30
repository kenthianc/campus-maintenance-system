# CampusCare Backend

The backend provides the CampusCare domain model, Django Admin, future web interface, and REST API.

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

Initial migrations have been generated but have not been applied. See the repository [development setup](../documentation/DEVELOPMENT_SETUP.md) and [project status](../documentation/PROJECT_STATUS.md).
