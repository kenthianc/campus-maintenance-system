# Architecture

## System overview

CampusCare uses one Django backend for business rules, persistence, administration, and REST APIs. PostgreSQL stores application data. Flutter provides the Android interface. Django Templates and Bootstrap will provide the Maintenance Administrator web interface.

```text
Flutter Android client ──┐
                        ├── Django REST API ── PostgreSQL
Administrator web UI ───┘          │
                                   ├── uploaded files
                                   └── notification services
```

## Backend applications

### accounts

Owns identity, authentication-compatible user data, and the three CampusCare roles.

### facilities

Owns the campus location hierarchy and service request categories.

### maintenance

Owns the service request lifecycle, technician assignments, uploaded evidence, and status history.

### notifications

Owns messages addressed to individual users. Delivery channels can be added later without changing maintenance records.

### reports

Will initially calculate summaries from operational tables. A stored report model should only be added when generated report artifacts or scheduled snapshots are required.

## Intended request workflow

```text
Submitted → Under review → Assigned → In progress → Resolved → Closed
                 │              │           │
                 └──────────────┴───────────┴── On hold

Submitted or active requests may also become Cancelled when permitted.
```

Every status transition should create a `StatusHistory` record. Assignment changes should preserve old assignments and mark only the current assignment as active.

The `maintenance.services.transition_request` service validates transitions, locks the request row during the change, updates lifecycle timestamps, and creates the corresponding history record in one database transaction.

## Authorization boundary

The Django backend is the authoritative permission layer. Flutter and template interfaces may hide unavailable actions, but every API and server-rendered action must independently verify the authenticated user's role and ownership.
