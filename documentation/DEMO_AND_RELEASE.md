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

Set `DJANGO_SETTINGS_MODULE=config.settings_deploy` in the deployment process. Provide a deployment-specific `DJANGO_SECRET_KEY`, database credentials, and a comma-separated `DJANGO_ALLOWED_HOSTS`. The profile disables debug mode, redirects HTTP to HTTPS, enables secure session and CSRF cookies, and sends a one-hour HSTS header for the serving host.

Build the production stylesheet from the repository root with `npm run build:css`. In the deployment environment, run `manage.py collectstatic --noinput` and `manage.py check --deploy`. The web server serves `/static/` from `STATIC_ROOT` and can cache fingerprinted files as immutable. `DJANGO_STATIC_ROOT` and `DJANGO_MEDIA_ROOT` can override the default directories. Keep `MEDIA_ROOT` on private storage and serve evidence through the authenticated download routes.

When a reverse proxy terminates TLS, enable `DJANGO_TRUST_PROXY_HTTPS=1` only after confirming that the proxy strips inbound `X-Forwarded-Proto` values, supplies the protocol itself, and is the sole route to the application. Check HTTPS, redirects, cookies, static assets, and private downloads again on the hosted staging URL. Review subdomain HSTS and browser preloading after the deployed domains are known. [Django deployment checklist](https://docs.djangoproject.com/en/5.2/howto/deployment/checklist/) · [Django proxy HTTPS settings](https://docs.djangoproject.com/en/5.2/ref/settings/#secure-proxy-ssl-header)

Use a separate database, storage, and demo accounts for the hosted evaluation. Configure the Android demo build with the hosted HTTPS API URL.

## Free professor demo plan

The December 15, 2026 preflight verified 45 Django tests, 22 Flutter tests, Flutter analysis, local migration checks, the Tailwind build, and Django static collection. All 47 Django tests passed after the hosted reviewer login was added. The free demo at [campuscare-demo.onrender.com](https://campuscare-demo.onrender.com/) runs commit `3bbedf6` from `deploy/free-professor-demo`.

### Phase 1 · Choose the free host and demo scope

- [x] Use a **Render Free web service** in Singapore for Django and the Render-assigned HTTPS URL. Request the service name `campuscare-demo`, subject to availability. Keep the workspace without a payment method so exceeding the included build or bandwidth allowance pauses the affected activity. The first request after 15 idle minutes can take about a minute. [Render free hosting](https://render.com/docs/free) · [Render regions](https://render.com/docs/regions)
- [x] Use a **Supabase Free** project in Singapore for PostgreSQL and a private attachment bucket. This keeps evidence outside Render's temporary filesystem and avoids the 30-day expiration of Render's free PostgreSQL plan. Supabase includes 500 MB of database space and 1 GB of file storage, and can pause the project after a week of inactivity. Check both services before the professor opens the link. [Render free hosting](https://render.com/docs/free) · [Supabase Free limits](https://supabase.com/pricing) · [Supabase regions](https://supabase.com/docs/guides/platform/regions)
- [x] Use synthetic data and dedicated demo accounts. Include the existing request workflow, attachments, and in-app notifications. Give the professor the administrator web link and a signed APK for the Requester and Technician screens. Public app-store distribution and additional features are outside the grading demo scope.

### Phase 2 · Deploy the free demo

- [x] Deploy commit `b819f93` to Render Free using `render.yaml`, `config.settings_demo`, Gunicorn, and WhiteNoise for `/static/`. Store secrets in the service environment.
- [x] Connect Django to Supabase PostgreSQL through the session pooler over TLS and set up the private `campuscare-evidence` bucket. Disable the Supabase Data API and keep database and file access behind Django. [Supabase database connections](https://supabase.com/docs/guides/database/connecting-to-postgres) · [Data API configuration](https://supabase.com/docs/guides/api/securing-your-api) · [Storage authentication](https://supabase.com/docs/guides/storage/s3/authentication)
- [x] Apply the migrations, build and collect the stylesheet, and seed 37 sample users and 72 requests. Verify administrator web sign-in, Requester and Technician API sign-in, and a real evidence upload and download. Signed-out and unrelated users were denied access to the evidence.

**Complete** The demo sign-in page and API respond over HTTPS, and the sample data loads.

#### Free provider setup

1. Create a Supabase **Free** project in Singapore. Disable the Data API, create the private `campuscare-evidence` bucket, enable the S3 protocol, and generate server-side S3 credentials.
2. In Render, create a **Blueprint** from the repository branch containing `render.yaml`. Verify the service plan is **Free**. Render generates the Django secret and supplies the hostname to Django. Enter the six Supabase values in the Blueprint prompts. [Render Blueprint setup](https://render.com/docs/infrastructure-as-code) · [Supabase S3 setup](https://supabase.com/docs/guides/storage/s3/authentication)

| Environment variable | Value |
| --- | --- |
| `SUPABASE_DB_HOST` | Host from Supabase **Connect → Session pooler** |
| `SUPABASE_DB_USER` | User from **Session pooler**, including the project suffix |
| `SUPABASE_DB_PASSWORD` | Supabase project database password |
| `SUPABASE_STORAGE_URL` | HTTPS endpoint from Supabase Storage S3 configuration |
| `SUPABASE_STORAGE_ACCESS_KEY` | S3 access key ID |
| `SUPABASE_STORAGE_SECRET_KEY` | S3 secret access key |

The Render start command applies migrations. After the service starts, use an ignored `backend/.env.demo` file on your workstation to seed the hosted database once. Enter the six Supabase settings above, the deployed hostname as `DJANGO_ALLOWED_HOSTS`, a local command-only `DJANGO_SECRET_KEY`, and a new `CAMPUSCARE_DEMO_PASSWORD` for the review accounts. Run these commands from `backend`.

```powershell
.\venv\Scripts\python.exe -m pip install -r requirements-demo.txt
.\venv\Scripts\python.exe -c "from dotenv import load_dotenv; load_dotenv('.env.demo'); from django.core.management import execute_from_command_line; execute_from_command_line(['manage.py', 'seed_demo_data', '--settings=config.settings_demo'])"
```

The demo profile seeds application roles without Django Admin privileges. When `CAMPUSCARE_PUBLIC_DEMO_PASSWORD` is configured, the login page displays that password for `maria.santos`, `bea.martinez`, and `tech.jose.cruz` only. Set the same value in the local demo environment before seeding. The other seeded accounts use `CAMPUSCARE_DEMO_PASSWORD`. Re-running the seed command refreshes the sample data and passwords. Add the verified public APK download link as `CAMPUSCARE_DEMO_APK_URL` in Render.

### Phase 3 · Resolve the deployment review and verify the demo

- [ ] Run `manage.py check --deploy` using the hosted configuration. Resolve the OpenAPI enum naming warning with stable schema names and review any schema changes, or document why the warning is accepted for this release.
- [ ] Review HSTS subdomains and preload separately against the actual domains. Record the chosen policy and the disposition of both warnings.
- [ ] Verify the certificate, HTTP-to-HTTPS redirect, proxy behavior, secure session and CSRF cookies, fingerprinted static assets, and authenticated evidence downloads. Confirm that signed-out and unauthorized users are denied access to private files.

**Complete when** all three known deployment warnings have a recorded disposition and the hosted checks pass.

### Phase 4 · Save a demo recovery copy

- [ ] Make a manual database export and copy the synthetic evidence files to private local storage. Verify that the database export can be read and the evidence copy contains the sample files.

**Complete when** the grading demo has a usable local recovery copy.

### Phase 5 · Sign Android and verify the full workflow

- [x] Configure release signing, build an APK using the demo HTTPS `API_BASE_URL`, and verify the public download against the signed build. The published APK includes ARM and x86_64 builds. [Download CampusCare for Android](https://github.com/kenthianc/campus-maintenance-system/releases/download/professor-demo-v1.0.0/CampusCare-1.0.0-Android.apk)
- [x] Install the signed APK on an Android emulator and verify the Requester and Technician queues load from the hosted demo.
- [ ] Submit a request with photo evidence as a Requester. Review and assign it in the administrator web interface. As the Technician, open the assignment, update its status, and resolve it with completion evidence. Close it as the administrator and verify history and in-app notifications from the relevant accounts.
- [ ] Record the Android build version, backend commit, device, and test results. Fix release-blocking failures and rerun affected checks.

**Complete when** the signed build and administrator web interface complete the workflow together on the hosted demo.

For a signed Android build, set `CAMPUSCARE_ANDROID_KEYSTORE` to the external PKCS12 keystore path and `CAMPUSCARE_ANDROID_KEYSTORE_PASSWORD` to its passphrase. The signing key uses the `campuscare-demo` alias. Build from `mobile` with `flutter build apk --release --dart-define=API_BASE_URL=https://campuscare-demo.onrender.com/api` and verify the signer with `apksigner` before publishing the APK.

### Phase 6 · Prepare the professor handoff

- [x] Verify that the signed-out HTTPS login page displays all three public reviewer accounts and the Android download. Verify administrator web sign-in and both mobile role sign-ins against the hosted demo.
- [ ] Prepare a short submission with the web link, APK, and a walkthrough from request submission to closure. The hosted sign-in page lists the public reviewer accounts. Keep the operator credentials and signing key private.

**Complete when** the student has a verified link, APK, and walkthrough ready to submit for grading.
