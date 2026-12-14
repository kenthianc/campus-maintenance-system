# CampusCare REST API

The API is available under `/api/`. Protected endpoints require `Authorization: Bearer <access token>`.

| Endpoint | Method | Access |
| --- | --- | --- |
| `/api/auth/token/` | POST | Username and password login |
| `/api/auth/register/` | POST | Public Requester registration with `username` and `password` |
| `/api/auth/token/refresh/` | POST | Refresh token |
| `/api/me/` | GET | Any authenticated user |
| `/api/me/photo/` | GET, PUT | Signed-in Requester or Technician, own photo |
| `/api/buildings/`, `/api/facilities/`, `/api/categories/` | GET | Any authenticated user |
| `/api/requests/` | GET | Requester sees own, Technician sees active assignments, Administrator sees all |
| `/api/requests/` | POST | Requester |
| `/api/requests/{id}/attachments/` | GET, POST | Users who can access the request |
| `/api/requests/{id}/attachments/{attachment_id}/download/` | GET | Users who can access the request |
| `/api/requests/{id}/transition/` | POST | Allowed role and status transition |
| `/api/assignments/` | GET | Technician sees own, Administrator sees all |
| `/api/assignments/assign/` | POST | Maintenance Administrator |
| `/api/notifications/` | GET | Recipient only |
| `/api/notifications/{id}/mark-read/` | POST | Recipient only |

Collection responses use page-number pagination with 20 records per page. Requests can be filtered by status, priority, category, and facility. Facilities can be filtered by building. Assignments can be filtered by technician and active state. Notifications can be filtered by read state.

Mobile lists can request `/api/requests/?summary=1` for paginated IDs, references, titles, statuses, and priorities. Retrieve `/api/requests/{id}/` for the latest description and status history. The default list response still includes its existing detail fields.

Request details and successful status updates include building and facility labels and attachment metadata. Authorized clients can open photo evidence through the attachment download endpoint. Status transitions can include optional notes.

The OpenAPI document is at `/api/schema/` and interactive documentation is at `/api/docs/`.

Attachment uploads use multipart form data with a `file` field and optional `caption`. Accepted formats are PNG, JPEG, and PDF up to 5 MB. Downloads require authentication and request access.

The current-user response includes `has_profile_photo`. Profile photo uploads use a multipart `photo` field and accept JPEG or PNG up to 5 MB and 16 megapixels. A successful upload replaces the account's photo and returns the resized JPEG. GET returns that JPEG or a 404 when the account has no photo.

The assignment and status workflows create in-app notifications for the affected recipients. The inbox is recipient-scoped, and opening a linked request also requires current access to that request. Push delivery remains planned.

Request creation and attachment uploads accept an optional UUID in the `Idempotency-Key` header. Keep the same key when retrying the same operation. The first successful submission returns `201 Created`, and a replay returns `200 OK` with the original resource. Request keys are scoped to the requester. Upload keys are scoped to the request and uploader.
