# Development Log

## 2026-12-14 - Mobile account flow verification

- Verified first launch, onboarding persistence, session restoration, both role sign-in flows, and compact account forms with simulated keyboard insets.
- Verified Requester registration and both roles' photo upload and retrieval against an isolated running backend. Confirmed the profile screen and photo control on the V2520.
- All 45 Django and 22 Flutter tests passed. The fresh Android emulator timed out during boot, so its end-to-end keyboard and gallery checks could not run.

## 2026-12-14 - Profile photos in the administrator interfaces

- Displayed account photos in request screens and Django Admin with initials for accounts without photos.
- Verified the CSS build, Django system and migration checks, and all 45 Django tests, including photo permissions.

## 2026-12-14 - Requester and Technician profiles

- Added mobile account profiles and private photo uploads with server-side validation and resizing.
- Verified Django system and migration checks, all 43 Django tests, Flutter analysis, and all 21 Flutter tests. Applied the reviewed account photo migration to the development database.

## 2026-12-14 - Android sign-in and registration refresh

- Reused the CampusCare welcome artwork in a shared account screen layout and added password visibility controls and submission feedback.
- Flutter static analysis reported no issues and all 18 tests passed, including compact sign-in with simulated keyboard insets and Requester registration.

## 2026-12-14 - Android first-run welcome

- Added a CampusCare welcome screen with a staggered entrance animation and reduced-motion support.
- Verified with Flutter widget tests that the app remembers completion, opens Requester registration from welcome, and skips onboarding when a session is restored.

## 2026-12-08 - Accessible request actions

- Replaced request-table Show and Delete text links with compact eye and trash icon buttons.
- Preserved the existing detail route and Django Admin deletion confirmation flow, with visible tooltips and screen-reader labels.
- Verified the Django system check, focused web tests, and Tailwind CSS build.

## 2026-12-04 — Administrator workspace refinement

- Grouped dashboard metrics by operational purpose, introduced a dark navigation rail, and combined queue filters and results into one surface.
- Django system check and all 21 Django tests passed.

## 2026-12-04 — Web and Android interface refresh

- Applied the CampusCare design system to Django sign-in, dashboard, queue, and request detail, and to the Flutter sign-in, request lists, detail, and submission form.
- Verified the Django system and migration checks, the 21-test Django suite, Flutter static analysis, and the Flutter widget suite, including compact sign-in at increased text scale.

## 2026-12-04 — Login entry point

- Removed the public welcome page after feedback.
- Routed `/` to administrator login with the dashboard as the destination after login.
- Restored the administrator dashboard and Flutter request list to their prior appearance.


## 2026-11-30 — Environment assessment

- Inspected the Django, PostgreSQL, Flutter, and Git environments.
- Verified Python 3.14.7 and Django 5.2.19.
- Verified the Django dependency set with `pip check`.
- Verified Django could connect to PostgreSQL 19 on the configured local port.
- Confirmed the database contained zero tables and no migration history.
- Verified Flutter 3.50.1 and Dart 3.14.0.
- Confirmed the workspace was not initially a Git repository.

## 2026-11-30 — Environment completion

- Added repository ignore rules.
- Moved the existing Django secret key into `backend/.env` without exposing it.
- Added `backend/.env.example` with placeholder values.
- Corrected the development email backend setting.
- Initialized Git on `main`.
- Created commit `f66c34c chore: initialize CampusCare project`.
- Repaired the standalone pgAdmin installation and restored local server registrations.
- Ran `flutter analyze` successfully.
- Ran the existing Flutter counter widget test successfully.
- Ran Django test discovery, which found zero tests.

## 2026-11-30 — Initial domain model

- Implemented the custom user model and three roles.
- Implemented buildings, facilities, and service categories.
- Implemented maintenance requests, assignments, attachments, and status history.
- Implemented user notifications.
- Added Django Admin registrations.
- Generated four initial CampusCare migration files.
- Ran `manage.py check` successfully.
- Confirmed `makemigrations --check --dry-run` detected no missing migrations.
- Compiled every initial migration to PostgreSQL SQL successfully.
- Reviewed the migration plan without applying it.
- Confirmed the database still contained zero tables.
- Created commit `ba66341 feat: add CampusCare domain models`.

## 2026-11-30 — Database and backend foundation

- Implemented explicit maintenance request status-transition rules.
- Added atomic request updates and status-history creation.
- Added seven backend tests.
- Created a temporary PostgreSQL test database and passed all seven tests.
- Applied all initial Django and CampusCare migrations successfully.
- Created the `admin.campuscare` Maintenance Administrator superuser.
- Added an idempotent `seed_demo_data` management command.
- Seeded 37 users, 8 buildings, 40 facilities, 10 categories, 72 requests, 54 assignments, 272 status-history records, and 126 notifications.
- Matched technician assignments to their service specialties.
- Ran the seed command twice and confirmed stable record counts.
- Verified zero duplicate active assignments, zero technician-specialty mismatches, and zero request/history status mismatches.
- Confirmed there are no missing or unapplied migrations.

## Known limitations

- The Flutter application does not yet support Technician work updates, attachments, or notifications.

## 2026-12-08 — Tailwind and Black & Gold visual foundation

- Added a pinned Tailwind CSS 4.3.5 CLI build for Django templates.
- Removed the Bootstrap CDN dependency from the operational administrator shell.
- Added source scanning for Django templates and generated the static CampusCare stylesheet.
- Applied the approved black, navy, gold, light gray, and white palette to the web shell and Flutter theme.
- Preserved existing routes, forms, permissions, API behavior, status transitions, and request history.
- Ran npm run build:css successfully.
- Passed 21 Django tests, manage.py check, and manage.py makemigrations --check --dry-run.
- Passed flutter analyze and all five Flutter widget tests.
- Completed a browser smoke check of the branded login screen at http://127.0.0.1:8000/admin/login/.

## 2026-12-08 — Administrator login split layout

- Added a project-owned hospital facilities-maintenance hero image at backend/maintenance/static/maintenance/images/login-facilities-maintenance.webp.
- Added responsive split login styling for desktop and stacked presentation for narrow screens.
- Preserved Django CSRF handling, authentication errors, password-reset link behavior, and the next redirect field.
- Verified the login layout in a browser at desktop and 375px mobile viewport sizes.

## 2026-12-08 — Responsive maintenance dashboard cards

- Replaced the separate dashboard metric panels with one consistent responsive card grid.
- Preserved all existing status-filter links and metric values.
- Added visible context, labels, counts, and request actions to every card.
- Verified dashboard rendering through the administrator web tests and passed all six maintenance web tests.

## 2026-12-08 — CampusCare logo branding

- Added the supplied CampusCare Service Shield emblem as a compact optimized sidebar asset.
- Replaced the letter mark in the administrator sidebar and login branding.
- Kept the CampusCare name in a light color against the navy palette for readability.
- Verified the branded login rendering in a browser and passed the Django checks and 21 backend tests.

## 2026-12-08 — Desktop shell sizing refinement

- Increased the desktop sidebar width to 15.5rem with a larger brand mark and comfortable navigation padding.
- Increased the workspace header height and horizontal spacing while retaining the compact mobile shell.
- Passed the Tailwind build, Django system check, 21 backend tests, and whitespace validation.

## 2026-12-08 — Request queue pagination

- Added server-side pagination with 10 maintenance requests per page.
- Added Previous and Next controls without page-number clutter.
- Preserved search and status filters while navigating between pages.
- Passed the full backend suite with 22 tests.

## 2026-12-08 — Sticky workspace header

- Made the Maintenance workspace header remain visible during page scrolling.
- Added a subtle surface separation treatment while preserving the existing responsive shell.
- Passed the Tailwind build, Django system check, and 22 backend tests.

## 2026-12-08 — Request table actions

- Replaced title-only request navigation with explicit Show actions.
- Added Delete actions beside the request data in both administrator tables.
- Routed deletion through Django Admin’s existing confirmation and authorization flow.
- Passed the focused maintenance web tests and full backend suite.

## 2026-12-01 — Flutter Android foundation

- Replaced the counter screen with CampusCare sign-in and request screens.
- Added HTTP API access, secure token storage, refresh handling, and a configurable API URL.
- Added Requester submission and role-scoped request lists.
- Passed Flutter analysis and the sign-in widget test.
- Broader administrator management endpoints and notification delivery remain pending.

## 2026-12-01 — Part 8 integration checks

- Added authenticated request attachment upload and download with format and size validation.
- Added role workflow and attachment privacy tests using a temporary PostgreSQL test database and temporary media directory.
- Passed 18 backend tests, Flutter analysis, and the Flutter widget test.
- Confirmed no missing or unapplied migrations.
- Ran the deployment check and recorded seven warnings for the development configuration.
- Added demonstration, backup, and production preparation instructions.

## 2026-12-01 — Technician mobile status updates

- Added confirmation-protected Technician actions to start assigned work, put active work on hold, and mark in-progress work resolved.
- Added success and error feedback and hid work actions from non-Technician roles.
- Added focused Flutter widget tests for successful updates, failed updates, and role-based visibility.
- Passed `flutter analyze` with no issues and all four Flutter widget tests.

## 2026-11-30 — Maintenance Administrator web workflow

- Added a Bootstrap dashboard, searchable request queue, and request detail page.
- Added role-protected technician assignment and status forms.
- Added browser workflow tests for access control and request actions.

## 2026-11-30 — Core REST API

- Added JWT login and refresh endpoints and current-user details.
- Added authenticated facility catalogs, role-scoped requests and assignments, and personal notifications.
- Routed status updates through the transactional workflow service.
- Added page-number pagination, filters, and OpenAPI documentation.
- Passed 13 backend tests using the temporary PostgreSQL test database.
- Confirmed no missing or unapplied migrations.
- Generated the OpenAPI schema with no errors and one enum naming warning.
- Added protected administrator logout and request deletion flows with accessible in-system confirmation dialogs, loading feedback, improved profile presentation, and request-detail timeline styling. Added focused web regression coverage.

## 2026-12-09 — Request retention and protected web downloads

- Removed the operational hard-delete route and disabled permanent maintenance request deletion in Django Admin. The existing cancellation workflow preserves related records and provides explicit confirmation of the status change.
- Routed attachment downloads on the request detail page through an administrator session check and disabled download caching.
- Passed all 28 backend tests, Django's system check, and the migration dry run with no model changes.
- Moved cancellation into the Request details card with a confirmation dialog and optional notes. All 28 backend tests passed after the change.

## 2026-12-09 — Dashboard and request queue performance

- The Dashboard uses one grouped count and one query for the recent requests and their facility and building details. The queue omits an unused category join and keeps its 10-row pages and two-query path for results.
- On 73 development requests, the Dashboard went from 11 to 2 SQL queries and from 9.90 ms to 4.61 ms median render time before the index was added.
- On 30,000 synthetic PostgreSQL requests, the optimized views measured the following median render times with and without the proposed `created_at` index. Each measurement used 12 timed renders after warm-up. Timings cover view rendering and SQL, excluding authentication middleware and browser loading.

| Scenario | Existing indexes | With recent-request index |
| --- | ---: | ---: |
| Dashboard | 31.81 ms | 7.71 ms |
| Request queue, first page | 43.46 ms | 7.07 ms |
| Status filter | 5.89 ms | 6.02 ms |
| Title substring search | 62.80 ms | 61.80 ms |
| Queue, page 1,000 | 72.38 ms | 18.23 ms |

- Checked the plans for reference, title, and facility searches. The cross-table substring search still scans matching data, and the queue keeps its existing pagination and search semantics.
- Applied and verified the index migration on the local development database. All 30 Django tests, the system check, the migration dry run, and the applied-migration check passed.

## 2026-12-09 — Administrator request workflow refinement

- Preserved the queue search, status filter, and page through request details and successful assignment, status, and cancellation submissions.
- Added form-level and inline errors, retained notes on failed submissions, and provided pending labels on update and logout buttons.
- Refined the shared View action, detail timeline, and profile. The cancellation and logout dialogs use native keyboard and focus handling.
- Passed all 33 Django tests, the system and migration checks, and the Tailwind build. Playwright verified the filtered queue, assignment and return link, responsive layout at 375 and 1,440 pixels, and keyboard dismissal and focus restoration for confirmation dialogs using synthetic data.

## 2026-12-09 — Web release verification

- Added the opt-in `config.settings_deploy` profile. Moved the Tailwind source outside the served assets after Django's fingerprinting found unresolved build-time imports. The minified stylesheet was unchanged by the move, and `collectstatic` generated 159 manifest entries.
- Rehearsed the administrator workflow in Edge over loopback HTTPS with a temporary PostgreSQL database and a local test certificate. At 375 px and 1,440 px, login, Dashboard, request filtering, detail, protected PDF download, assignment, status updates, return navigation, and logout passed. Verified keyboard tooltip dismissal and dialog focus restoration. No page overflow, broken assets, or browser JavaScript errors appeared during these runs.
- Verified HTTPS redirection, an HSTS header for the serving host, secure session and CSRF cookies, fingerprinted static assets, and private attachment routes. The deployment check still reports the API enum-name warning and the optional HSTS subdomain and preload settings. Hosted certificate trust, proxy behavior, and domain-wide HSTS still need verification on the eventual staging host.
- Ran 33 Django tests, the system and migration checks, Flutter analysis, and all five Flutter widget tests successfully.

The following browser measurements are medians of five direct navigations per page after one warm-up. The browser cache was disabled. Sizes include the HTML and loaded resource bodies with compression disabled on the loopback server.

| Page | Body size | Load at 375 px | Load at 1,440 px |
| --- | ---: | ---: | ---: |
| Sign-in | 153.6 KiB | 81 ms | 91 ms |
| Dashboard | 49.8 KiB | 119 ms | 105 ms |
| Requests | 52.4 KiB | 105 ms | 120 ms |
| Request detail | 41.1 KiB | 120 ms | 126 ms |

The fingerprinted CampusCare stylesheet is 19,133 bytes, or 4,657 bytes when gzipped. The CampusCare JavaScript is 2,310 bytes, or 777 bytes when gzipped.

## 2026-12-09 — Mobile photo evidence and recoverable submission

- Added optional camera and gallery photos with previews, captions, and app-private request drafts. The app preserves a saved request's reference when a photo cannot upload and retries that photo separately.
- Added optional UUID retry keys to request creation and attachment upload. Regression tests verify one request, one status-history entry, and one stored photo across replays, with the uploaded photo linked on the administrator's request page.
- Passed all 35 Django tests, Django's system and migration checks, Flutter analysis, and all 7 Flutter tests. Applied the reviewed migration to the local database and installed and launched the debug APK on the V2520 over USB.

## 2026-12-10 — Mobile request loading and reconnection

- The mobile queue loads one page of summaries initially, builds rows as needed, and fetches current details when a request opens. Failed refreshes retain previously loaded rows.
- Restoring a session uses local credentials. Temporary network or refresh errors preserve the session, and concurrent protected requests share a token refresh. Confirmed authentication expiry returns the user to sign-in.
- The request form caches catalog results during the session and loads only the selected building's facilities. Existing drafts recover the building from their saved facility.
- Measured the local list response at 3,790 versus 518 bytes for the demo Requester and 4,591 versus 535 bytes for the demo Technician. Each response in this comparison contained four requests.
- Passed all 36 Django tests, Django's system and migration checks, Flutter analysis, and all 12 Flutter tests. Installed and launched the updated debug APK on the V2520 over USB.

- Added the CampusCare web sign-in route and verified that successful administrator login opens the Dashboard, including when the form submits a Django Admin return URL. All 38 Django tests passed.

## 2026-12-12 — Technician work orders and repair evidence

- Added location labels and authenticated photo previews to work orders. The mobile timeline displays the latest update first.
- Added optional status notes and an optional after photo on resolution. A failed photo upload keeps the request open and reuses the photo's upload key on retry.
- Passed all 38 Django tests, the migration dry run, Flutter analysis, and all 13 Flutter tests.

## 2026-12-12 — Mobile notification inbox and profile baseline

- Added recipient-scoped assignment and status notifications, with a paginated inbox, read state, and links to current work orders. Passed all 38 Django tests, migration checks, Flutter analysis, and all 14 Flutter tests, including an inbox check at 180% text scaling.
- Installed the 26.2 MB ARM64 profile APK on the V2520. Five Android Activity launches reported 1,890, 1,800, 1,710, 1,490, and 1,842 ms, for a 1,800 ms median.
- Opened the Requester and Technician queues and their notification inboxes on the V2520. On-device TalkBack and Flutter scroll frame timing remain pending.
- Local API first-page medians over seven warm requests were 75.2 ms for the Requester and 79.0 ms for the Technician. The inbox API medians were 74.9 ms and 63.7 ms. These API timings exclude on-device rendering.

## 2026-12-12 — Public mobile Requester registration

- Added account creation to mobile sign-in. Registration uses a username and password, applies Django password validation, and assigns only the Requester role.
- Passed 40 Django tests and 15 Flutter tests, along with the migration dry run and Flutter analysis. The tests cover public access, privilege restrictions, duplicate usernames, invalid passwords, and the return to sign-in after registration.

## 2026-12-15 — Free professor demo deployment preparation

- Added a Render Free Blueprint and a demo settings profile for Supabase PostgreSQL, private evidence storage, and compressed static assets. The demo seed creates CampusCare role accounts without Django Admin privileges.
- Passed 46 Django tests and the system, migration dry-run, and applied-migration checks. The local demo profile collected 159 static files and passed checks for HTTPS redirects, secure cookies, fingerprinted CSS, and private media routing.
- Deployed `b819f93` from `deploy/free-professor-demo` to Render Free. Applied migrations and seeded a separate Supabase database. Verified the hosted HTTPS redirect, secure CSRF cookie, fingerprinted CSS, all three role sign-ins, and evidence upload and download. The API denied the evidence to a signed-out visitor and an unrelated requester. [Hosted demo](https://campuscare-demo.onrender.com/)

## 2026-12-15 — Publish reviewer accounts and the Android APK

- Deployed `3bbedf6` and verified that the public sign-in page displays three reviewer usernames, their shared demo password, and the Android download. Verified sign-in for all three reviewer roles.
- Published the signed CampusCare 1.0.0 APK and confirmed the anonymous download matched the verified build. Installed the APK on an Android emulator and loaded the Requester and Technician queues from the hosted backend. [APK release](https://github.com/kenthianc/campus-maintenance-system/releases/tag/professor-demo-v1.0.0)
- Passed all 47 Django tests, Django system and migration checks, Flutter analysis, and all 22 Flutter tests.

## 2026-12-15 — Mobile request header and Requester menu

- Added the CampusCare emblem beside the shared request header title. The Requester Profile menu opens the account screen or signs out, and the request list refreshes with a pull-down gesture.
- Flutter analysis reported no issues and all 23 tests passed. Widget coverage verifies the header at 320 logical pixels, both Requester menu actions, pull-to-refresh on an empty list, and retention of existing requests when refresh fails.
