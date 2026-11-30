# CampusCare REST API

The API is available under `/api/`. Protected endpoints require `Authorization: Bearer <access token>`.

| Endpoint | Method | Access |
| --- | --- | --- |
| `/api/auth/token/` | POST | Username and password login |
| `/api/auth/token/refresh/` | POST | Refresh token |
| `/api/me/` | GET | Any authenticated user |
| `/api/buildings/`, `/api/facilities/`, `/api/categories/` | GET | Any authenticated user |
| `/api/requests/` | GET | Requester sees own, Technician sees active assignments, Administrator sees all |
| `/api/requests/` | POST | Requester |
| `/api/requests/{id}/transition/` | POST | Allowed role and status transition |
| `/api/assignments/` | GET | Technician sees own, Administrator sees all |
| `/api/assignments/assign/` | POST | Maintenance Administrator |
| `/api/notifications/` | GET | Recipient only |
| `/api/notifications/{id}/mark-read/` | POST | Recipient only |

Collection responses use page-number pagination with 20 records per page. Requests can be filtered by status, priority, category, and facility. Facilities can be filtered by building. Assignments can be filtered by technician and active state. Notifications can be filtered by read state.

The OpenAPI document is at `/api/schema/` and interactive documentation is at `/api/docs/`.

The API currently covers the core request and assignment workflow. File upload endpoints, notification delivery, and broader administrator management endpoints are planned separately.
