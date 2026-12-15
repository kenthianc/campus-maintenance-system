import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('offline startup preserves the saved session and reconnect can load requests', () async {
    FlutterSecureStorage.setMockInitialValues({
      'access': 'saved-access',
      'refresh': 'saved-refresh',
      'profile:$apiBase': '{"id":7,"role":"requester"}',
    });
    var online = false;
    final api = CampusCareApi(
      client: MockClient((request) async {
        if (!online) throw http.ClientException('No connection');
        return http.Response('{"results":[],"next":null}', 200);
      }),
    );

    expect(await api.restore(), isTrue);
    expect(api.cachedProfile?['role'], 'requester');
    await expectLater(api.getRequestPage(), throwsA(isA<ApiConnectionError>()));
    expect(await api.storage.read(key: 'refresh'), 'saved-refresh');
    online = true;
    expect((await api.getRequestPage()).items, isEmpty);
  });

  test('temporary refresh failure keeps credentials and a confirmed expiry clears them', () async {
    FlutterSecureStorage.setMockInitialValues({
      'access': 'old',
      'refresh': 'renew',
    });
    var refreshStatus = 503;
    final api = CampusCareApi(
      client: MockClient((request) async {
        return http.Response(
          '{}',
          request.url.path.endsWith('/refresh/') ? refreshStatus : 401,
        );
      }),
    );
    await api.restore();
    var sessionExpired = false;
    api.onSessionExpired = () => sessionExpired = true;
    await expectLater(
      api.getRequestPage(),
      throwsA(
        isA<ApiRequestError>().having(
          (error) => error.statusCode,
          'status',
          503,
        ),
      ),
    );
    expect(sessionExpired, isFalse);
    expect(await api.storage.read(key: 'refresh'), 'renew');

    refreshStatus = 401;
    await expectLater(
      api.getRequestPage(),
      throwsA(
        isA<ApiRequestError>().having(
          (error) => error.statusCode,
          'status',
          401,
        ),
      ),
    );
    expect(sessionExpired, isTrue);
    expect(await api.storage.read(key: 'refresh'), isNull);
  });

  test(
    'profile and queue share one token refresh when both receive a 401',
    () async {
      FlutterSecureStorage.setMockInitialValues({
        'access': 'old',
        'refresh': 'renew',
      });
      final refreshStarted = Completer<void>();
      final respond = Completer<void>();
      var refreshCalls = 0;
      final api = CampusCareApi(
        client: MockClient((request) async {
          if (request.url.path.endsWith('/refresh/')) {
            refreshCalls++;
            if (!refreshStarted.isCompleted) refreshStarted.complete();
            await respond.future;
            return http.Response('{"access":"new"}', 200);
          }
          if (request.headers['authorization'] != 'Bearer new') {
            return http.Response('{}', 401);
          }
          return request.url.path.endsWith('/me/')
              ? http.Response('{"id":7,"role":"requester"}', 200)
              : http.Response('{"results":[],"next":null}', 200);
        }),
      );
      await api.restore();
      final profile = api.getProfile();
      final queue = api.getRequestPage();
      await refreshStarted.future;
      respond.complete();
      expect((await profile)['id'], 7);
      expect((await queue).items, isEmpty);
      expect(refreshCalls, 1);
    },
  );

  test('catalog entries are reused by endpoint and can be refreshed', () async {
    final calls = <String>[];
    final api = CampusCareApi(
      client: MockClient((request) async {
        calls.add(request.url.query);
        return http.Response('{"results":[],"next":null}', 200);
      }),
    );
    await api.getCatalog('/facilities/?building=1');
    await api.getCatalog('/facilities/?building=1');
    await api.getCatalog('/facilities/?building=2');
    await api.getCatalog('/facilities/?building=1', refresh: true);
    expect(calls, ['building=1', 'building=2', 'building=1']);
  });

  testWidgets(
    'loads one page, fetches current details, and keeps earlier results on refresh failure',
    (tester) async {
      final api = QueueTestApi();
      await tester.pumpWidget(
        MaterialApp(
          home: RequestListPage(api: api, onSignOut: () {}),
        ),
      );
      await tester.pumpAndSettle();
      expect(api.pages, [null]);
      expect(find.text('First request'), findsOneWidget);
      expect(find.text('Second request'), findsNothing);

      await tester.tap(find.text('First request'));
      await tester.pumpAndSettle();
      expect(api.details, ['/requests/1/']);
      expect(find.text('Latest description from the server'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(api.pages, [null]);

      await tester.tap(find.text('Load more requests'));
      await tester.pumpAndSettle();
      expect(api.pages, [null, '/requests/?summary=1&page=2']);
      expect(find.text('Second request'), findsOneWidget);

      api.offline = true;
      await tester.drag(find.byType(RefreshIndicator), const Offset(0, 350));
      await tester.pumpAndSettle();
      expect(find.text('Could not refresh requests'), findsOneWidget);
      expect(find.text('First request'), findsOneWidget);
    },
  );
}

class QueueTestApi extends CampusCareApi {
  final pages = <String?>[];
  final details = <String>[];
  bool offline = false;

  @override
  Future<Map<String, dynamic>> getProfile() async => {
    'id': 7,
    'role': 'requester',
  };

  @override
  Future<RequestPage> getRequestPage([String? next]) async {
    pages.add(next);
    if (offline) throw const ApiConnectionError('Offline');
    return next == null
        ? RequestPage([row(1, 'First request')], '/requests/?summary=1&page=2')
        : RequestPage([row(2, 'Second request')], null);
  }

  @override
  Future<dynamic> get(String path) async {
    details.add(path);
    return {
      ...row(1, 'First request'),
      'description': 'Latest description from the server',
      'status_history': [],
    };
  }

  Map<String, dynamic> row(int id, String title) => {
    'id': id,
    'title': title,
    'reference_number': 'CC-$id',
    'priority': 'medium',
    'status': 'submitted',
  };
}
