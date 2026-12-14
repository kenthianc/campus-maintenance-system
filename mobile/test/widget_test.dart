import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mobile/main.dart';
import 'package:mobile/requester_registration.dart';
import 'package:mobile/welcome_page.dart';

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('compact registration scrolls above the keyboard', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(1.8),
            viewInsets: const EdgeInsets.only(bottom: 140),
          ),
          child: child!,
        ),
        home: RequesterRegistrationPage(api: RegistrationTestApi()),
      ),
    );
    final submit = find.widgetWithText(FilledButton, 'Create account');
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Enter a username'), findsOneWidget);
    expect(find.text('Enter at least 8 characters'), findsOneWidget);
  });

  testWidgets(
    'registers a requester and returns to sign-in with the username',
    (tester) async {
      final api = RegistrationTestApi();
      await tester.pumpWidget(CampusCareApp(api: api));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Create a requester account'));
      await tester.tap(find.text('Create a requester account'));
      await tester.pumpAndSettle();
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'new.requester');
      await tester.enterText(fields.at(1), 'Safe-test-password!');
      await tester.enterText(fields.at(2), 'Does not match');
      await tester.tap(find.byTooltip('Show confirm password'));
      await tester.pump();
      expect(
        tester
            .widgetList<EditableText>(find.byType(EditableText))
            .last
            .obscureText,
        isFalse,
      );
      final createAccount = find.widgetWithText(FilledButton, 'Create account');
      await tester.ensureVisible(createAccount);
      await tester.pumpAndSettle();
      await tester.tap(createAccount);
      await tester.pumpAndSettle();
      expect(find.text('Passwords must match'), findsOneWidget);
      expect(api.registeredName, isNull);
      await tester.enterText(fields.at(2), 'Safe-test-password!');
      await tester.ensureVisible(createAccount);
      await tester.pumpAndSettle();
      await tester.tap(createAccount);
      await tester.pumpAndSettle();
      expect(api.registeredName, 'new.requester');
      expect(find.text('new.requester'), findsOneWidget);
      expect(
        find.text('Requester account created. Sign in to continue.'),
        findsOneWidget,
      );
    },
  );
  testWidgets('first launch shows welcome and persists the sign-in choice', (
    tester,
  ) async {
    await tester.pumpWidget(CampusCareApp(api: TestApi()));
    await tester.pumpAndSettle();
    expect(find.byType(WelcomePage), findsOneWidget);
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.byType(SignInPage), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(CampusCareApp(api: TestApi()));
    await tester.pumpAndSettle();
    expect(find.byType(WelcomePage), findsNothing);
    expect(find.byType(SignInPage), findsOneWidget);
  });

  testWidgets('welcome respects reduced motion on a compact screen', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
            disableAnimations: true,
            textScaler: TextScaler.linear(1.8),
          ),
          child: WelcomePage(),
        ),
      ),
    );
    final transitions = find.descendant(
      of: find.byType(WelcomePage),
      matching: find.byType(FadeTransition),
    );
    expect(transitions, findsNWidgets(4));
    for (final transition in tester.widgetList<FadeTransition>(transitions)) {
      expect(transition.opacity.value, 1);
    }
    await tester.ensureVisible(find.text('Create a requester account'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a restored session opens requests without onboarding', (
    tester,
  ) async {
    await tester.pumpWidget(CampusCareApp(api: RestoredRequesterApi()));
    await tester.pumpAndSettle();
    expect(find.byType(RequestListPage), findsOneWidget);
    expect(find.byType(WelcomePage), findsNothing);
  });

  testWidgets(
    'Compact sign in scrolls above the keyboard and labels required fields',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.8),
              viewInsets: const EdgeInsets.only(bottom: 140),
            ),
            child: child!,
          ),
          home: SignInPage(api: TestApi(), onSignIn: () {}),
        ),
      );
      await tester.ensureVisible(find.text('Sign in'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Enter your username'), findsOneWidget);
      expect(find.text('Enter your password'), findsOneWidget);
    },
  );

  testWidgets(
    'sign-in can show and hide the password and prevents resubmission',
    (tester) async {
      final api = PendingSignInApi();
      await tester.pumpWidget(
        MaterialApp(
          home: SignInPage(api: api, onSignIn: () {}),
        ),
      );
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.first, 'campus.user');
      await tester.enterText(fields.last, 'example-password');
      final password = find.byType(EditableText).last;
      expect(tester.widget<EditableText>(password).obscureText, isTrue);
      await tester.tap(find.byTooltip('Show password'));
      await tester.pump();
      expect(tester.widget<EditableText>(password).obscureText, isFalse);
      await tester.tap(find.byTooltip('Hide password'));
      await tester.pump();
      expect(tester.widget<EditableText>(password).obscureText, isTrue);

      await tester.ensureVisible(find.text('Sign in'));
      await tester.tap(find.text('Sign in'));
      await tester.pump();
      final pending = find.widgetWithText(FilledButton, 'Signing in…');
      expect(tester.widget<FilledButton>(pending).onPressed, isNull);
      await tester.tap(pending);
      expect(api.attempts, 1);

      api.response.completeError(
        const ApiRequestError(401, 'Invalid username or password'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Invalid username or password'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Sign in'))
            .onPressed,
        isNotNull,
      );
    },
  );

  testWidgets('Technician starts, holds, resumes, and resolves work', (
    tester,
  ) async {
    final api = StatusTestApi();
    await tester.pumpWidget(
      MaterialApp(
        home: RequestDetailPage(
          api: api,
          request: requestData('assigned'),
          userRole: 'technician',
        ),
      ),
    );

    await tester.tap(find.text('Start work'));
    await tester.pumpAndSettle();
    expect(
      find.text('Change status from Assigned to In progress?'),
      findsOneWidget,
    );

    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(api.lastPath, '/requests/42/transition/');
    expect(api.lastBody, {'status': 'in_progress'});
    expect(find.text('Status: In progress'), findsOneWidget);
    expect(find.text('Request marked In progress.'), findsOneWidget);

    await tester.tap(find.text('Put on hold'));
    await tester.pumpAndSettle();
    expect(
      find.text('Change status from In progress to On hold?'),
      findsOneWidget,
    );
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('Status: On hold'), findsOneWidget);

    await tester.tap(find.text('Start work'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('Status: In progress'), findsOneWidget);

    await tester.tap(find.text('Mark resolved'));
    await tester.pumpAndSettle();
    expect(
      find.text('Change status from In progress to Resolved?'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextFormField), 'Replaced the fixture.');
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(api.lastBody, {
      'status': 'resolved',
      'notes': 'Replaced the fixture.',
    });
    expect(find.text('Status: Resolved'), findsOneWidget);
  });

  testWidgets('Technician sees a status update error', (tester) async {
    final api = ErrorResponseApi();
    await tester.pumpWidget(
      MaterialApp(
        home: RequestDetailPage(
          api: api,
          request: requestData('in_progress'),
          userRole: 'technician',
        ),
      ),
    );

    await tester.tap(find.text('Mark resolved'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(
      find.text('This role cannot make the requested status change.'),
      findsOneWidget,
    );
    expect(find.text('Could not update request'), findsOneWidget);
    expect(find.text('Status: In progress'), findsOneWidget);
  });

  testWidgets('Non-technicians do not see technician status actions', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: RequestDetailPage(
          api: StatusTestApi(),
          request: requestData('assigned'),
          userRole: 'requester',
        ),
      ),
    );

    expect(find.text('Technician actions'), findsNothing);
    expect(find.text('Start work'), findsNothing);
    expect(find.text('Put on hold'), findsNothing);
  });
}

class TestApi extends CampusCareApi {
  @override
  Future<bool> restore() async => false;
}

class PendingSignInApi extends TestApi {
  final response = Completer<void>();
  int attempts = 0;

  @override
  Future<void> signIn(String username, String password) {
    attempts++;
    return response.future;
  }
}

class RestoredRequesterApi extends TestApi {
  @override
  Future<bool> restore() async => true;

  @override
  Future<Map<String, dynamic>> getProfile() async => {'role': 'requester'};

  @override
  Future<RequestPage> getRequestPage([String? next]) async =>
      const RequestPage([], null);
}

class RegistrationTestApi extends TestApi {
  String? registeredName;

  @override
  Future<void> registerRequester(String username, String password) async {
    registeredName = username;
  }
}

class StatusTestApi extends CampusCareApi {
  String? lastPath;
  Map<String, dynamic>? lastBody;

  @override
  Future<dynamic> post(String path, Map<String, dynamic> body) async {
    lastPath = path;
    lastBody = body;
    return {
      ...requestData(body['status'] as String),
      'status_history': [
        {'new_status': 'in_progress', 'notes': ''},
      ],
    };
  }
}

class ErrorResponseApi extends CampusCareApi {
  @override
  Future<http.Response> request(
    String method,
    String path,
    Map<String, dynamic>? body,
  ) async => http.Response(
    '{"detail":"This role cannot make the requested status change."}',
    403,
  );
}

Map<String, dynamic> requestData(String status) => {
  'id': 42,
  'reference_number': 'CC-000042',
  'title': 'Broken light',
  'description': 'The light is not working.',
  'priority': 'medium',
  'status': status,
  'status_history': <dynamic>[],
};
