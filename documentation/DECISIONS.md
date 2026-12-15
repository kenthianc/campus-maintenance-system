# Technical Decisions

## 2026-11-30 — Use a custom user model from the first migration

CampusCare requires stable role information for Requesters, Maintenance Administrators, and Technicians. Extending `AbstractUser` preserves Django authentication while allowing project-specific profile fields.

## 2026-11-30 — Use PostgreSQL as the application database

The project stack requires PostgreSQL. The local CampusCare database runs on PostgreSQL 19 and is configured through environment variables.

## 2026-11-30 — Separate domain ownership by Django application

Accounts, facilities, maintenance operations, notifications, and reports have separate applications. Relationships may cross applications, while each model remains in the application responsible for its lifecycle.

## 2026-11-30 — Preserve operational history

Users, facilities, and categories referenced by maintenance records use protected deletion. Status changes and assignment changes remain available for accountability and reporting.

## 2026-11-30 — Permit one active assignment per request

A request may be reassigned over time. Old assignments remain stored as inactive records, while a conditional database constraint allows only one active assignment.

## 2026-11-30 — Calculate reports from operational data initially

The `reports` application does not yet store a report model. Dashboards and summaries will query maintenance data until scheduled snapshots or generated report files create a clear storage requirement.

## 2026-11-30 — Keep runtime logs out of Git

Development milestones belong in `DEVELOPMENT_LOG.md`. Runtime logs are local or deployment-managed artifacts and may contain operational details, so Git ignores them.

## 2026-11-30 — Centralize request status transitions

Request status changes use a transaction-based service. The service validates the allowed transition, locks the request during the update, manages resolved and closed timestamps, and creates status history atomically.

## 2026-11-30 — Keep development seed data deterministic

The development seed command uses stable identifiers and updates existing seed records. Repeated runs produce consistent counts and support reproducible demonstrations and tests. Seed account passwords remain in the ignored local environment file.

## 2026-12-08 — Use Tailwind CSS for the administrator operational interface

The Django operational templates use a pinned Tailwind CSS 4.3.5 CLI build. The build scans Django templates and emits a static stylesheet without adding a runtime JavaScript UI dependency. Django Admin remains separately styled through its existing template system.

## 2026-12-08 — Adopt the Black & Gold Elegance palette

CampusCare uses black #000000, navy #14213D, gold #FCA311, light gray #E5E5E5, and white #FFFFFF as shared brand tokens across the Django interface and Flutter theme. Status colors retain semantic meaning where success, warning, and error communication requires additional contrast-safe colors.

## 2026-12-09 — Retain maintenance requests in the administrator web interface

Administrators use the existing Cancelled status for eligible requests. The transition records who cancelled the request and preserves assignments, attachments, notifications, and previous status history. Permanent request deletion is disabled in the operational web interface and Django Admin. Any future purge requires a defined retention policy.

## 2026-12-09 — Index recent request ordering

The Dashboard and the unfiltered request queue order requests by creation time. On 30,000 synthetic requests, PostgreSQL scanned and sorted the request rows for these pages. A descending `created_at` index let PostgreSQL read the newest rows in order and stop at the page limit. The existing status index continues to support filtering, and substring search keeps its current behavior.

## 2026-12-09 — Opt-in HTTPS deployment settings

Hosted deployments use `config.settings_deploy` to enable HTTPS and secure cookies, require explicit hosts, and serve fingerprinted static assets. The default configuration continues to support local development. The web server serves collected assets outside Django, and uploaded maintenance evidence stays in private storage.

## 2026-12-09 — Save mobile reports before uploading optional evidence

Flutter stores an app-private draft per API environment and signed-in account. The client keeps the request key and the selected photo key across retries. Django scopes the request key to its requester and the photo key to the request and uploader. A replay returns the original resource, allowing a requester to recover from a dropped response without creating another request or attachment.

## 2026-12-14 — Store private profile photos with accounts

Store a bounded, resized JPEG in a separate account photo record. A replacement commits atomically with no file cleanup, and ordinary user queries do not fetch image bytes. The photo endpoint authorizes access against the signed-in account.

The administrator web photo endpoint uses session authentication and requires the Maintenance Administrator role or Django staff permission to view or change users. Request and user list queries load photo availability without loading the JPEG bytes.

## 2026-12-15 — Use free hosting for the professor demo

Plan a Render Free web service with Gunicorn and WhiteNoise for Django and a Supabase Free project for PostgreSQL and private attachment storage. Choose Singapore for both services. Using private object storage preserves evidence across Render restarts while keeping file access behind Django's authenticated routes. The grading demo uses synthetic data, dedicated demo accounts, Render's HTTPS hostname, and a signed Android APK. See [Phase 1 of the demo plan](DEMO_AND_RELEASE.md#phase-1--choose-the-free-host-and-demo-scope) for free-tier limits and scope.
