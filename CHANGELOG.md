# Changelog

All notable CampusCare project changes are recorded here.

## Unreleased

### Added

- Added a free demo deployment profile for Render with Supabase PostgreSQL and private attachment storage. Demo accounts use CampusCare application roles without Django Admin privileges.
- Added reviewer sign-in details and a signed Android APK download to the hosted demo login page.

### Changed

- Added the CampusCare emblem to the Android request header and grouped Requester account and logout actions in the Profile menu. Requester lists refresh with a pull-down gesture.
- Show Requester and Technician profile photos alongside names in the maintenance workspace and in Django Admin user records.

- Redesigned Android sign-in and Requester registration with an illustrated CampusCare header, password visibility controls, and submission progress.

- Added public Requester registration from the mobile sign-in screen.
- Mobile Requesters and Technicians can read assignment and status notifications and open the linked request.
- Technician work orders show building, facility, and evidence. Status updates accept notes, and resolution can include an optional after photo.
- CampusCare web sign-in opens the Maintenance Dashboard after successful authentication.
- Moved the login emblem from the hero photo to the sign-in panel above “CampusCare operations”.
- Mobile request lists now load page by page and open current details on demand. The app preserves saved sessions through temporary network failures and narrows facility choices by building.
- Mobile requesters can save drafts and attach optional photo evidence. Interrupted submissions and uploads can retry on the same request.
- Added an HTTPS deployment settings profile and kept Tailwind build sources out of Django's collected static files.
- Preserved request queue search, status filter, and page through request details and updates. Improved keyboard access, form feedback, and the administrator profile and confirmation dialogs.
- Reduced Dashboard database queries and indexed recent-request ordering for the Dashboard and Maintenance Requests queue.
- Removed the Delete action from the Dashboard and Maintenance Requests tables.
- Disabled permanent maintenance request deletion in the web interface and Django Admin. Administrators can cancel eligible requests from the Request details card and retain their history.

- Refined the administrator workspace with a dark navigation rail, a focused triage dashboard, and an integrated request queue toolbar.
- Refreshed the CampusCare administrative site and Android workflows with shared colors, readable status labels, responsive layouts, and clearer form and request feedback.
- Migrated the administrator operational interface from Bootstrap CDN styling to a pinned Tailwind CSS 4.3.5 build using the approved black, navy, gold, light gray, and white palette.
- Redesigned the administrator login as a responsive split layout with a hospital facilities-maintenance hero image and preserved Django authentication behavior.
- Reworked the maintenance dashboard metrics into a uniform responsive card grid with readable context, counts, and request actions.
- Added the supplied CampusCare Service Shield logo to the administrator sidebar and login branding with a light label treatment.
- Increased the desktop navigation rail and workspace header proportions for a more familiar enterprise website layout.
- Limited the administrator request queue to 10 rows per page with compact Previous and Next navigation that preserves active filters.
- Made the “Maintenance workspace” header sticky so it stays visible while scrolling.
- Added explicit Show and Delete actions to request tables, with Delete routed through Django Admin confirmation and permissions.
- Replaced text-only request actions with accessible eye and trash icon buttons, including tooltips and screen-reader labels.

### Added

- Added a mobile profile for Requesters and Technicians, including an account photo that they can add or replace from their gallery.

- Added an animated first-run welcome screen with sign-in and Requester registration shortcuts in the Android app.

- Authenticated attachment upload and download with file validation and request privacy checks.
- Integration workflow tests and a demonstration and release checklist.
- Flutter Android sign-in, secure token storage, request lists, details, and Requester submission.
- Flutter Technician controls to start work, put a request on hold, and mark it resolved with confirmation and outcome feedback.
- Maintenance Administrator dashboard and request workflow using Django Templates with Tailwind CSS.
- Core REST API with JWT authentication, role-scoped requests and assignments, facility catalogs, notifications, filtering, pagination, and OpenAPI documentation.
- Six API integration tests.
- Project documentation and AI-assisted development guidance.
- Enforced maintenance request status-transition service with atomic history creation.
- Idempotent realistic development seed command.
- Seven backend tests for user roles, status transitions, timestamps, assignment validation, and database constraints.
- Initial custom user model with Requester, Maintenance Administrator, and Technician roles.
- Building, facility, and service category models.
- Maintenance request, technician assignment, attachment, and status history models.
- Notification model.
- Django Admin registrations for the initial domain models.
- Initial migration files for `accounts`, `facilities`, `maintenance`, and `notifications`.

### Changed

- Routed `/` to administrator login, with the dashboard as the post-login destination.

- Django now reads its secret key from the local environment file.
- Django email uses the console backend during development.
- Flutter documentation now describes the CampusCare mobile client.
- Initial migrations have been applied to the CampusCare PostgreSQL database.

### Security

- Protected request-detail attachment downloads with administrator session authorization and disabled response caching.
- Added repository ignore rules for secrets, virtual environments, local databases, build output, and logs.

## 2026-11-30

### Added

- Initialized the Git repository on `main`.
- Verified Django, PostgreSQL, Flutter, Dart, and the existing Flutter widget test.
- Repaired the standalone pgAdmin installation and restored local server registrations.
- Added CampusCare-native delete and logout confirmation dialogs with protected POST workflows, improved administrator profile context, action-button spacing, and a responsive request-detail timeline.
