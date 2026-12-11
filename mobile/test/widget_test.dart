import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mobile/main.dart';

void main() {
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
      await tester.ensureVisible(find.text('Create account'));
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();
      expect(find.text('Passwords must match'), findsOneWidget);
      expect(api.registeredName, isNull);
      await tester.enterText(fields.at(2), 'Safe-test-password!');
      await tester.ensureVisible(find.text('Create account'));
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();
      expect(api.registeredName, 'new.requester');
      expect(find.text('new.requester'), findsOneWidget);
      expect(
        find.text('Requester account created. Sign in to continue.'),
        findsOneWidget,
      );
    },
  );
  testWidgets('CampusCare shows sign in', (tester) async {
    await tester.pumpWidget(CampusCareApp(api: TestApi()));
    await tester.pumpAndSettle();
    expect(find.text('CampusCare'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('Compact sign in scrolls and labels required fields', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.8)),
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
  });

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
