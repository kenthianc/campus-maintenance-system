import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/main.dart';
import 'package:mobile/profile_page.dart';

final testPhoto = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+j0s8AAAAASUVORK5CYII=',
);

void main() {
  for (final role in ['Requester', 'Technician']) {
    testWidgets('$role can sign in and open their profile', (tester) async {
      final api = ProfileTestApi(role.toLowerCase());
      FlutterSecureStorage.setMockInitialValues({'welcome_completed': 'true'});
      await tester.pumpWidget(CampusCareApp(api: api));
      await tester.pumpAndSettle();
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.first, 'alex.rivera');
      await tester.enterText(fields.last, 'Test-password-123!');
      final signIn = find.widgetWithText(FilledButton, 'Sign in');
      await tester.ensureVisible(signIn);
      await tester.pumpAndSettle();
      await tester.tap(signIn);
      await tester.pumpAndSettle();
      expect(api.signedInUsername, 'alex.rivera');
      await tester.tap(find.byTooltip('Profile'));
      await tester.pumpAndSettle();
      if (role == 'Requester') {
        expect(find.text('Log out'), findsOneWidget);
        await tester.tap(find.text('Account'));
        await tester.pumpAndSettle();
      }
      expect(find.text('Alex Rivera'), findsOneWidget);
      expect(find.text(role), findsOneWidget);
      expect(find.text('AR'), findsOneWidget);
    });
  }

  testWidgets(
    'Requester header fits a narrow screen and refreshes an empty list',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final api = ProfileTestApi('requester');
      var signedOut = false;
      await tester.pumpWidget(
        MaterialApp(
          home: RequestListPage(api: api, onSignOut: () => signedOut = true),
        ),
      );
      await tester.pumpAndSettle();

      final logo = find.descendant(
        of: find.byType(AppBar),
        matching: find.byType(Image),
      );
      final title = find.text('CampusCare');
      expect(tester.getTopLeft(logo).dx, lessThan(tester.getTopLeft(title).dx));
      expect(find.byTooltip('Notifications'), findsOneWidget);
      expect(find.byTooltip('Refresh'), findsNothing);
      expect(find.byTooltip('Sign out'), findsNothing);
      expect(find.text('No requests yet'), findsOneWidget);

      await tester.drag(find.byType(RefreshIndicator), const Offset(0, 350));
      await tester.pumpAndSettle();
      expect(api.requestPageLoads, 2);

      await tester.tap(find.byTooltip('Profile'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Log out'));
      await tester.pumpAndSettle();
      expect(api.signOutCalls, 1);
      expect(signedOut, isTrue);
    },
  );

  testWidgets(
    'photo selection uploads to the account and displays the returned photo',
    (tester) async {
      final api = ProfileTestApi('requester');
      await tester.pumpWidget(
        MaterialApp(
          home: ProfilePage(
            api: api,
            initialProfile: await api.getProfile(),
            imagePicker: ProfileGalleryPicker(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add photo'));
      await tester.pumpAndSettle();
      expect(api.uploadedFilename, 'avatar.png');
      expect(find.text('Change photo'), findsOneWidget);
      final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
      expect((avatar.foregroundImage as MemoryImage).bytes, testPhoto);
    },
  );
}

class ProfileTestApi extends CampusCareApi {
  ProfileTestApi(this.role);

  final String role;
  String? uploadedFilename;
  String? signedInUsername;
  int requestPageLoads = 0;
  int signOutCalls = 0;

  @override
  Future<void> signIn(String username, String password) async {
    signedInUsername = username;
  }

  @override
  Future<Map<String, dynamic>> getProfile() async => {
    'id': 42,
    'role': role,
    'first_name': 'Alex',
    'last_name': 'Rivera',
    'username': 'alex.rivera',
    'has_profile_photo': false,
  };

  @override
  Future<RequestPage> getRequestPage([String? next]) async {
    requestPageLoads++;
    return const RequestPage([], null);
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
  }

  @override
  Future<Uint8List> saveProfilePhoto(Uint8List bytes, String filename) async {
    uploadedFilename = filename;
    return bytes;
  }
}

class ProfileGalleryPicker extends Fake implements ImagePicker {
  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async => XFile.fromData(testPhoto, path: 'avatar.png');
}
