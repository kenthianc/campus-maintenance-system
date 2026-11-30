# Demonstration and release checklist

## Local demonstration

1. Confirm PostgreSQL is running and start Django from `backend` with `.\venv\Scripts\python.exe manage.py runserver 0.0.0.0:8000`.
2. Start the Pixel 6 emulator and run `flutter run -d emulator-5554` from `mobile`.
3. Sign in as a Requester and submit a request with a facility, category, title, and description.
4. Sign in as a Maintenance Administrator at `http://127.0.0.1:8000/dashboard/`. Review the request and assign a Technician.
5. Sign in as that Technician in the Android app, open the assigned request, and use **Start work**, **Put on hold**, and **Mark resolved** as appropriate. Confirm each status change in the request detail.
6. Return to the administrator dashboard to verify status history and close a resolved request.

The seeded dataset contains 8 buildings, 40 facilities, 10 categories, and 72 requests. Development passwords are stored in the ignored `backend/.env` file. The local custom accounts created for the Requester and Technician can also be used.

## Verification before a presentation

From `backend` run `manage.py check`, `manage.py migrate --check`, and `manage.py test`. From `mobile` run `flutter analyze` and `flutter test`. Confirm the emulator can sign in and load the request list while the backend is running.

## Database backup

Use PostgreSQL 19's `pg_dump` from a PowerShell terminal. Substitute the local database name and user from `backend/.env`. The tool prompts for the database password when `-W` is used.

```powershell
& 'C:\Program Files\PostgreSQL\19\bin\pg_dump.exe' -h localhost -p 5433 -U YOUR_DB_USER -W -F c -f campuscare-backup.dump YOUR_DB_NAME
& 'C:\Program Files\PostgreSQL\19\bin\pg_restore.exe' --list campuscare-backup.dump
```

Store the backup outside Git and restrict access to it. Include the `backend/media` directory when attachments exist. Test restoration into a separate database before relying on a backup for recovery.

## Production preparation

Before deployment, set a strong environment secret, disable `DEBUG`, specify deployed hosts, serve the site over HTTPS, enable secure session and CSRF cookies, configure static and media storage, and replace local HTTP API URLs with HTTPS. The current development database and seed accounts are for local demonstration. Define real user provisioning and rotate shared demo credentials before exposing the system publicly.

No hosting platform has been selected yet, so deployment commands and automated backups depend on that choice.
