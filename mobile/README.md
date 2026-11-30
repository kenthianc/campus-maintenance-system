# CampusCare Mobile

This Flutter application will provide the CampusCare Android interface for Requesters and Technicians.

## Current state

The project currently contains Flutter's generated counter application. Flutter analysis and the generated counter widget test pass.

## Planned Requester features

- Sign in and manage a basic profile
- Submit a maintenance request with a location, category, description, and attachments
- Track request status and history
- Receive request notifications

## Planned Technician features

- View active assignments
- Accept an assignment
- Update work status and notes
- Upload completion evidence
- Mark work as resolved

## Development commands

```powershell
flutter pub get
flutter analyze
flutter test
flutter run
```

The Android application identifier is `com.campuscare.mobile`. API configuration and secure authentication storage will be added with the REST API integration.
