# Logging

## Development log

`DEVELOPMENT_LOG.md` records verified project milestones, commands, and known limitations. It is maintained in Git.

## Runtime logs

Runtime `.log` files are ignored by Git. Development output should go to the console unless a temporary local file is needed for diagnosis.

Recommended backend log categories include:

- authentication success and failure
- request creation and status transitions
- assignment and reassignment
- attachment acceptance and rejection
- permission denial
- notification delivery failure
- unexpected application errors

## Audit records

Business events that users or administrators must review later belong in database records rather than ordinary text logs. `StatusHistory` already provides the first audit trail for request lifecycle changes.

Assignment history must remain stored through inactive `Assignment` records. Future high-risk administrative actions may require a dedicated audit event model.

## Sensitive data

Logs must not contain passwords, authentication tokens, Django secret keys, complete environment files, or uploaded file contents. Personal details should only be logged when they are necessary for an authorized operational purpose.

## Production direction

Production logging should use structured records, timestamps, severity levels, request correlation identifiers, retention limits, and restricted access. The final destination will depend on the deployment platform.
