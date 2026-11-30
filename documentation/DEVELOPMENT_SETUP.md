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
