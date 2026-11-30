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
