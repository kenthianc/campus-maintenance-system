# Security

## Secrets

- Store local secrets in `backend/.env`.
- Keep `.env` ignored by Git.
- Use separate secrets and database credentials for each environment.
- Rotate a credential if it is accidentally exposed.
- Treat `CAMPUSCARE_DEMO_PASSWORD` as a local-only development credential.
- Replace or remove seeded accounts before any public or production deployment.

## Authentication and authorization

- Use the custom `accounts.User` model from the first migration.
- Validate JWT access and refresh behavior on the backend.
- Enforce Requester ownership and Technician assignment rules on every endpoint.
- Restrict administrative actions to Maintenance Administrators.
- Use Django's password hashing and validation features.

## File uploads

- Set file size limits.
- Allow only required image and document types.
- Generate safe stored filenames.
- Keep uploaded media outside executable static directories.
- Keep uploaded maintenance evidence in private storage. Serve downloads through the authenticated web or API views and keep the media directory out of public web server routes.
- Treat user-provided filenames and content types as untrusted.

## Web security

- Keep CSRF protection enabled for session-based forms.
- Keep `DEBUG` disabled in production.
- Configure explicit production hosts.
- Use HTTPS for deployed clients and APIs.
- Configure secure cookies and production security headers.

## Data handling

- Prefer account deactivation over deleting users with maintenance history.
- Restrict access to contact details and uploaded evidence.
- Avoid collecting personal information that the maintenance workflow does not need.
- Define backup and retention requirements before deployment.

## Dependency and code review

- Review dependency changes before upgrading.
- Run Django checks, backend tests, Flutter analysis, and Flutter tests before release.
- Review generated migrations before applying them to shared databases.
