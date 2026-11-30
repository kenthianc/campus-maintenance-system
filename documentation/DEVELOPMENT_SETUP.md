# Development Setup

These instructions use Windows PowerShell from the repository root.

## Backend

### Environment file

Copy `backend/.env.example` to `backend/.env` and replace every placeholder with a local value. Never commit `backend/.env`.

Required keys include:

```text
DJANGO_SECRET_KEY
DB_NAME
DB_USER
DB_PASSWORD
DB_HOST
DB_PORT
CAMPUSCARE_DEMO_PASSWORD
```

### Activate the virtual environment

```powershell
cd backend
.\venv\Scripts\Activate.ps1
```

### Install dependencies

```powershell
python -m pip install -r requirements.txt
```

### Validate configuration

```powershell
python manage.py check
python manage.py makemigrations --check --dry-run
python manage.py migrate --plan
```

### Apply migrations after review

```powershell
python manage.py migrate
```

### Create the first administrator

```powershell
python manage.py createsuperuser
```

The existing development database already contains the seeded `admin.campuscare` superuser. Its local password is the value of `CAMPUSCARE_DEMO_PASSWORD` in `backend/.env`.

### Create or refresh development data

```powershell
python manage.py seed_demo_data
```

The command is deterministic and idempotent. It creates or updates:

- 3 Maintenance Administrators
- 10 Technicians with different specialties
- 24 Requesters from student, faculty, and staff departments
- 8 campus buildings and 40 facilities
- 10 maintenance categories
- 72 requests with varied priorities and lifecycle states
- 54 technician assignments
- 272 status-history records
- 126 notifications

Useful demo usernames include `admin.campuscare`, `tech.angelo.reyes`, and `juan.delos-santos`. All seeded users share the local demo password stored in `.env`.

### Run the backend

```powershell
python manage.py runserver
```

## Flutter

```powershell
cd mobile
flutter pub get
flutter analyze
flutter test
flutter run
```

For an Android emulator, the backend will normally be reached through the emulator's host-machine address rather than `localhost`. Store the API base URL in an environment-specific mobile configuration when the API client is implemented.

## pgAdmin

Use the standalone current-user pgAdmin installation. CampusCare connects to the local PostgreSQL 19 service using the values in `backend/.env`.

pgAdmin is a management interface. Django communicates directly with PostgreSQL and does not depend on pgAdmin being open.
