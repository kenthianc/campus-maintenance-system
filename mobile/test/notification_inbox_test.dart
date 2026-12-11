import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/campuscare_api.dart';
import 'package:mobile/notification_inbox.dart';

void main() {
  testWidgets(
    'inbox marks an item read and opens its work order at larger text',
    (tester) async {
      final api = InboxApi();
      int? opened;
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.8)),
            child: child!,
          ),
          home: NotificationInbox(
            api: api,
            openRequest: (id) async {
              opened = id;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Unread'), findsOneWidget);
      await tester.tap(find.text('New assignment'));
      await tester.pumpAndSettle();
      expect(api.markReadPath, '/notifications/3/mark-read/');
      expect(opened, 42);
      expect(find.textContaining('Unread'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}

class InboxApi extends CampusCareApi {
  String? markReadPath;

  Map<String, dynamic> item(bool isRead) => {
    'id': 3,
    'maintenance_request': 42,
    'title': 'New assignment',
    'message': 'CC-42: Broken light',
    'is_read': isRead,
  };

  @override
  Future<RequestPage> getNotificationPage([String? next]) async =>
      RequestPage([item(false)], null);

  @override
  Future<dynamic> post(String path, Map<String, dynamic> body) async {
    markReadPath = path;
    return item(true);
  }
}
