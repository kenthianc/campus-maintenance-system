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

## Start the web system and mobile app

The web interface and mobile app use the same Django backend. Keep the backend running in its own PowerShell window while using either client. The database configured in `backend/.env` must be running.

### 1. Start the Django backend

From the repository root:

```powershell
cd backend
.\venv\Scripts\python.exe manage.py check
.\venv\Scripts\python.exe manage.py runserver 0.0.0.0:8000
```

Keep this window open. Binding to `0.0.0.0` lets a physical phone on the same network reach the API.

Open the web sign-in page on the computer at <http://127.0.0.1:8000/>. After signing in, the web system opens the Maintenance Dashboard at <http://127.0.0.1:8000/dashboard/>.

### 2. Run the mobile app in an Android emulator

In a second PowerShell window, from the repository root:

```powershell
cd mobile
flutter pub get
flutter devices
flutter run -d emulator-5554
```

Use the emulator device ID shown by `flutter devices` if it differs from `emulator-5554`. The emulator build uses `http://10.0.2.2:8000/api` by default to reach Django on the host computer.

### 3. Install and run the mobile app on a physical Android phone

1. Connect the computer and phone to the same Wi-Fi network. Enable Android Developer options and USB debugging, connect the phone by USB, and approve its debugging prompt.
2. Find the computer's Wi-Fi IPv4 address with:

   ```powershell
   ipconfig
   ```

   Use the computer's Wi-Fi address, not the phone's address. For example, the address used during local testing was `192.168.254.101`.
3. Add that IPv4 address to `ALLOWED_HOSTS` in `backend/config/settings.py`, keeping the existing entries. For example:

   ```python
   ALLOWED_HOSTS = ['localhost', '127.0.0.1', '10.0.2.2', '192.168.254.101']
   ```

   Replace the example address with the computer's current Wi-Fi IPv4 address. This is for local development only. Restart the backend if it was already running.
4. In a second PowerShell window, build and launch directly on the phone. Replace the example IP with the same computer address added to `ALLOWED_HOSTS`:

   ```powershell
   cd mobile
   flutter pub get
   flutter devices
   flutter run -d 10AFAB0P76002S9 --dart-define=API_BASE_URL=http://192.168.254.101:8000/api
   ```

   Replace `10AFAB0P76002S9` with the phone's device ID shown by `flutter devices`. Keep Django running, and keep both devices on the same Wi-Fi.

At the sign-in screen, use the CampusCare account username (not an email address) and its password.

To create and install a debug APK instead of using `flutter run`, run these commands from `mobile` (with the IP and device ID replaced as above):

```powershell
flutter build apk --debug --dart-define=API_BASE_URL=http://192.168.254.101:8000/api
adb devices
adb install -r .\build\app\outputs\flutter-apk\app-debug.apk
```

The APK is at `mobile/build/app/outputs/flutter-apk/app-debug.apk`. If the computer's IP changes, rebuild the app with its new IP. Local HTTP and debug APKs are for development; use HTTPS and a properly signed release build for distribution.

If the phone cannot connect, confirm both devices are on the same Wi-Fi, Django is still running, the computer's current Wi-Fi IPv4 address is in both the API URL and `ALLOWED_HOSTS`, and Windows Firewall allows Python on the private network.

### Flutter checks

Run from `mobile`:

```powershell
flutter analyze
flutter test
```

## pgAdmin

Use the standalone current-user pgAdmin installation. CampusCare connects to the local PostgreSQL 19 service using the values in `backend/.env`.

pgAdmin is a management interface. Django communicates directly with PostgreSQL and does not depend on pgAdmin being open.
