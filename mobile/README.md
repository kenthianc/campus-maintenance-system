# CampusCare Mobile

This Flutter application will provide the CampusCare Android interface for Requesters and Technicians.

## Current state

The app now supports sign-in, secure token storage, request lists and details, and Requester submission. Technician updates, attachments, and notifications remain pending.

For the Android emulator, run Django with `python manage.py runserver 0.0.0.0:8000`. The default API URL is `http://10.0.2.2:8000/api`. Override it with `--dart-define=API_BASE_URL=<url>`.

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
