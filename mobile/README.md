# CampusCare Mobile

This Flutter application will provide the CampusCare Android interface for Requesters and Technicians.

## Current state

The app supports sign-in, secure token storage, request lists and details, Requester submission with optional photo evidence, and Technician status updates. New request drafts are stored on the device per account and server. When a request succeeds but its photo upload fails, the app preserves the request reference so the Requester can retry on that request or return to the queue.

The queue loads the first page of request summaries and fetches more as you scroll. Open an item to fetch current details and history. A failed refresh keeps previously loaded results available, and a temporary connection failure preserves the session. In the request form, pick a building to see its active facilities.

Open Notifications from the top bar to see assignment and status updates. Opening a notification marks it read and opens its request when current permissions allow access.

Choose **Create a requester account** on the sign-in screen to register with a username and password. After registration, sign in with that account to submit and track requests.

For repeatable Android startup checks, build with `flutter build apk --profile --target-platform android-arm64 --dart-define=API_BASE_URL=http://127.0.0.1:8000/api`. Install the profile APK on the USB device, run `adb reverse tcp:8000 tcp:8000`, and take the median `TotalTime` from five runs of `adb shell am start -W -S -n com.campuscare.mobile/.MainActivity`. This measures Activity launch. Use a Flutter performance trace for list rendering and scrolling.

For the Android emulator, run Django with `python manage.py runserver 0.0.0.0:8000`. The default API URL is `http://10.0.2.2:8000/api`. Override it with `--dart-define=API_BASE_URL=<url>`.

## Open the app on the Pixel 6 emulator

1. From `backend`, run `.\venv\Scripts\python.exe manage.py runserver 0.0.0.0:8000`.
2. If needed, start the emulator with `flutter emulators --launch Pixel_6_-_CampusCare_Emulator`.
3. From `mobile`, run `flutter run -d emulator-5554`. The installed app appears as **CampusCare**.
4. Sign in as `juan.delos-santos` for a Requester or `tech.angelo.reyes` for a Technician. Their password is `CAMPUSCARE_DEMO_PASSWORD` in the ignored `backend/.env` file.

Open the administrator interface at `http://127.0.0.1:8000/dashboard/` in your computer browser.

## Run on a physical Android phone

Connect the computer and phone to the same Wi-Fi, enable USB debugging, and build with the computer's Wi-Fi IPv4 address as the API base URL. Follow the [step-by-step local web and mobile setup](../documentation/DEVELOPMENT_SETUP.md#3-install-and-run-the-mobile-app-on-a-physical-android-phone) for the `ALLOWED_HOSTS` configuration, launch command, and APK installation instructions.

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

The Android application identifier is `com.campuscare.mobile`. API configuration and secure authentication storage are implemented. Android debug builds allow local HTTP for emulator development.
