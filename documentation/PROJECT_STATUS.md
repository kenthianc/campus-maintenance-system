# Project Status

Last updated on December 15, 2026.

## Completed

- Added an animated first-run Android welcome screen with reduced-motion support and shortcuts to sign-in and Requester registration.
- Redesigned Android sign-in and Requester registration with password visibility controls and shared validation and loading styles.
- Added Requester and Technician profiles with account names, roles, and private profile photos.
- Show mobile account photos in the Maintenance Administrator request screens and Django Admin user records.

- Implemented the shared CampusCare design system across the administrative site and Flutter request workflows.
- Django backend project and five domain applications created.
- Python virtual environment and pinned backend dependencies installed.
- PostgreSQL connection configured through `backend/.env`.
- Connection to local PostgreSQL 19 on port 5433 verified.
- Flutter project and Android application identifier configured.
- Flutter SDK and Dart constraint verified as compatible.
- Git repository initialized on branch `main`.
- Secrets, generated files, and local development artifacts ignored by Git.
- Custom user model and three system roles implemented.
- Facility, request, assignment, attachment, status history, and notification models implemented.
- Django Admin registrations implemented for the initial models.
- Initial migration files generated and compiled successfully for PostgreSQL.
- Initial migrations applied successfully to PostgreSQL.
- Initial Maintenance Administrator superuser created.
- Realistic development data created for users, facilities, requests, assignments, histories, and notifications.
- Atomic request status-transition rules implemented.
- Seven backend model and workflow tests added and passed.
- JWT login, refresh, current-user, facility catalog, request, assignment, and notification API endpoints implemented.
- Role-scoped API access and page-number pagination configured.
- Thirteen backend tests passed, including API integration tests.
- Maintenance Administrator dashboard, request queue, request detail, assignment, and status forms implemented.
- The root URL opens CampusCare sign-in for visitors. A successful Maintenance Administrator login opens the Dashboard.
- Flutter sign-in, secure token storage, request lists, details, and Requester submission implemented.
- Mobile visitors can create Requester accounts from sign-in without an invitation.
- Mobile Requesters can attach camera or gallery photos, recover a draft, and retry uploading evidence to the saved request.
- Mobile lists load summaries page by page. Request details load on demand, temporary connection failures preserve the saved session, and the request form filters facilities by building.
- Technician status updates for assigned requests implemented in Flutter, with confirmation and success/error feedback.
- Technician work orders show building, facility, and photo previews. Status updates accept notes and resolution supports an optional after photo.
- Requesters and Technicians can read and open in-app assignment and status notifications.
- Authenticated PNG, JPEG, and PDF uploads and downloads added with request access checks.
- Eighteen backend tests and the Flutter widget test passed during Part 8 verification.
- Flutter static analysis completed with no issues.
- Existing Flutter counter widget test passed.
- Tailwind CSS 4.3.5 build pipeline added for the Django operational interface.
- Bootstrap CDN styling removed from the operational templates.
- Black, navy, gold, light gray, and white design tokens applied to the web shell and Flutter theme.
- Administrator web cancellation preserves request history, and request-detail attachments use authenticated downloads.
- The administrator Dashboard renders in two SQL queries, and recent requests use a creation-time index for Dashboard and queue ordering.
- The administrator request workflow preserves queue filters and pagination and retains notes when an update fails validation.
- Added an opt-in HTTPS deployment settings profile and verified Django static asset collection.
- Deployed the free professor demo on Render with a Supabase PostgreSQL database and private evidence storage. Verified administrator web sign-in, both mobile roles through the API, and protected evidence upload and download. [Hosted demo](https://campuscare-demo.onrender.com/)
- Published reviewer credentials and a signed Android APK on the hosted login page. Verified the public download and both mobile queues using the installed release APK on an Android emulator. [APK release](https://github.com/kenthianc/campus-maintenance-system/releases/tag/professor-demo-v1.0.0)
- Added the CampusCare emblem to the Android request header and a Requester Profile menu with Account and Log out actions. The Requester list uses pull-to-refresh.

## Pending

- Implement notification delivery.
- Add broader administrator management endpoints as the web interface is built.
- Expand the Maintenance Administrator web interface with facility, category, and user management.
- Add push notification delivery.
- Expand API tests for additional edge cases and administrator workflows.
- Complete the hosted deployment review, run the full request workflow with the signed Android build, and prepare the professor handoff.

## Database state

The configured PostgreSQL database contains the complete initial Django and CampusCare schema. All current migrations are applied.

The development dataset contains 37 users, 8 buildings, 40 facilities, 10 categories, 72 requests, 54 assignments, 272 status-history records, and 126 notifications.

The separate Supabase demo database has all migrations applied and contains seeded synthetic records.

## Latest verified commands

- The account-flow verification passed all 45 Django tests, all 22 Flutter tests, and Flutter static analysis. Django system and migration checks passed.
- An isolated HTTP smoke test verified Requester registration, both mobile roles' sign-in and profile photo updates, and photo retrieval in new sessions.

- `manage.py check` passed with zero issues.
- `manage.py makemigrations --check --dry-run` reported no changes.
- `manage.py migrate --check` reported no unapplied migrations.
- `manage.py test` passed all seven backend tests using a temporary PostgreSQL test database.
- `manage.py test` passed all thirteen backend tests after API implementation.
- OpenAPI schema generation completed with no errors and one enum naming warning.
- Two consecutive `seed_demo_data` runs produced identical record counts.
- `flutter analyze` reported no issues.
- `flutter test` passed all four widget tests, including Technician status confirmation, error feedback, and role-based visibility.
- `manage.py check --deploy` reported seven warnings for the local development configuration.
- `npm run build:css` completed successfully.
- `manage.py test` passed 21 backend tests after the UI migration.
- `flutter analyze` reported no issues after the palette update.
- `flutter test` passed all five Flutter widget tests after the palette update.
