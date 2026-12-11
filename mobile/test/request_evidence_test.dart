import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile/campuscare_api.dart';
import 'package:mobile/main.dart' show RequestDetailPage;
import 'package:mobile/new_request_page.dart';
import 'package:mobile/request_draft.dart';

void main() {
  testWidgets('technician retries the same after photo before resolving', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(480, 960));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = RepairApi();
    await tester.pumpWidget(
      MaterialApp(
        home: RequestDetailPage(
          api: api,
          request: api.details,
          userRole: 'technician',
          imagePicker: GalleryPicker(),
        ),
      ),
    );
    expect(find.text('Building: Science Hall'), findsOneWidget);
    await tester.tap(find.text('Mark resolved'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Fixture replaced.');
    await tester.tap(find.text('Choose photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(api.transitionBody, isNull);
    expect(find.text('Could not update request'), findsOneWidget);
    await tester.tap(find.text('Mark resolved'));
    await tester.pumpAndSettle();
    expect(find.text('Fixture replaced.'), findsOneWidget);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(api.uploadKeys, hasLength(2));
    expect(api.uploadKeys.toSet(), hasLength(1));
    expect(api.transitionBody, {
      'status': 'resolved',
      'notes': 'Fixture replaced.',
    });
    expect(find.text('Status: Resolved'), findsOneWidget);
  });
  test(
    'a draft survives a fresh store and is isolated by account and backend',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'campuscare-drafts-',
      );
      addTearDown(() => directory.delete(recursive: true));
      RequestDraftStore store(
        int account, {
        String backend = 'https://campus.test/api',
      }) => RequestDraftStore(
        accountId: account,
        apiBase: backend,
        supportDirectory: () async => directory,
      );

      final original = store(7);
      await original.save({'title': 'Flickering light'});
      await original.save({
        'title': 'Flickering light',
        'requestId': 42,
        'reference': 'CC-SAVED',
      });
      expect((await store(7).load())?['reference'], 'CC-SAVED');
      expect(await store(8).load(), isNull);
      expect(await store(7, backend: 'https://other.test/api').load(), isNull);
      await original.clear();
      expect(await original.load(), isNull);
    },
  );

  testWidgets(
    'an uncertain submission and a failed photo upload resume without a new request',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(450, 1450));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final api = EvidenceApi();
      final store = MemoryDraftStore();
      final picker = GalleryPicker();
      Future<void> openDraft() async {
        await tester.pumpWidget(
          MaterialApp(
            home: NewRequestPage(
              api: api,
              accountId: 7,
              draftStore: store,
              imagePicker: picker,
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await openDraft();
      expect(find.text('Science Hall'), findsOneWidget);
      expect(find.text('Room 101'), findsOneWidget);
      await tester.tap(find.text('Choose photo'));
      await tester.pumpAndSettle();
      expect(picker.sourceUsed, ImageSource.gallery);
      expect(store.data?['photo'], storedPhotoName);
      expect(store.data?['building'], 3);
      expect(
        api.catalogPaths,
        containsAll(['/buildings/', '/facilities/?building=3']),
      );

      await tester.tap(find.text('Submit request'));
      await tester.pumpAndSettle();
      expect(find.text('Retry submission'), findsOneWidget);
      expect(store.data?['submitting'], true);
      expect(api.uploads, isEmpty);

      await tester.tap(find.text('Retry submission'));
      await tester.pumpAndSettle();
      expect(api.submissions, ['original-key', 'original-key']);
      expect(find.text('Request CC-SAVED saved'), findsOneWidget);
      expect(find.text('Retry photo upload'), findsOneWidget);
      expect(store.data?['requestId'], 42);

      await tester.pumpWidget(const SizedBox.shrink());
      await openDraft();
      expect(find.text('Request CC-SAVED saved'), findsOneWidget);
      await tester.tap(find.text('Retry photo upload'));
      await tester.pumpAndSettle();
      expect(api.submissions, hasLength(2));
      expect(api.uploads, [(42, storedPhotoKey), (42, storedPhotoKey)]);
      expect(store.data, isNull);
    },
  );
}

const storedPhotoKey = '746e1a93-7077-4a90-9cfa-9ef3bbcbaf4c';
const storedPhotoName = '$storedPhotoKey.png';

class MemoryDraftStore extends Fake implements RequestDraftStore {
  Map<String, dynamic>? data = {
    'submissionKey': 'original-key',
    'title': 'Flickering light',
    'description': 'A ceiling fixture flickers.',
    'facility': 1,
    'category': 2,
  };

  final file = MemoryPhoto();

  @override
  Future<Map<String, dynamic>?> load() async => data;

  @override
  Future<void> save(Map<String, dynamic> data) async => this.data = data;

  @override
  Future<File> savePhoto(XFile selected) async => file;

  @override
  Future<File> photo(String name) async => file;

  @override
  Future<void> clear() async => data = null;
}

class MemoryPhoto extends Fake implements File {
  final bytes = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVQIHWP4z8DwHwAFgAI/ScLbtAAAAABJRU5ErkJggg==',
  );

  @override
  String get path => '/draft/$storedPhotoName';

  @override
  Uri get uri => Uri.file(path);

  @override
  Future<bool> exists() async => true;

  @override
  Future<int> length() async => bytes.length;

  @override
  Future<Uint8List> readAsBytes() async => bytes;

  @override
  Future<FileSystemEntity> delete({bool recursive = false}) async => this;
}

class GalleryPicker extends Fake implements ImagePicker {
  ImageSource? sourceUsed;

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    sourceUsed = source;
    return XFile.fromData(Uint8List.fromList([1, 2, 3]), path: 'selected.png');
  }
}

class RepairApi extends CampusCareApi {
  final uploadKeys = <String>[];
  Map<String, dynamic>? transitionBody;
  final details = <String, dynamic>{
    'id': 42,
    'title': 'Broken light',
    'reference_number': 'CC-REPAIR',
    'description': 'A ceiling fixture flickers.',
    'priority': 'medium',
    'status': 'in_progress',
    'building_name': 'Science Hall',
    'facility_name': 'Room 101',
    'facility_code': '101',
    'status_history': [],
    'attachments': [],
  };

  @override
  Future<void> uploadRequestPhoto(
    int requestId, {
    required String path,
    required String key,
    required String caption,
  }) async {
    uploadKeys.add(key);
    if (uploadKeys.length == 1) {
      throw const ApiConnectionError('Upload interrupted');
    }
  }

  @override
  Future<dynamic> post(String path, Map<String, dynamic> body) async {
    transitionBody = body;
    return {...details, 'status': 'resolved'};
  }
}

class EvidenceApi extends CampusCareApi {
  final submissions = <String>[];
  final uploads = <(int, String)>[];
  final catalogPaths = <String>[];

  @override
  Future<dynamic> get(String path) async => {'id': 1, 'building': 3};

  @override
  Future<List<dynamic>> getAll(String path) async {
    catalogPaths.add(path);
    return switch (path) {
      '/buildings/' => [
        {'id': 3, 'name': 'Science Hall'},
      ],
      '/facilities/?building=3' => [
        {'id': 1, 'name': 'Room 101'},
      ],
      '/categories/' => [
        {'id': 2, 'name': 'Electrical'},
      ],
      _ => throw StateError('Unexpected catalog path: $path'),
    };
  }

  @override
  Future<Map<String, dynamic>> submitRequest(
    Map<String, dynamic> body,
    String key,
  ) async {
    submissions.add(key);
    if (submissions.length == 1) throw TimeoutException('Response lost');
    return {'id': 42, 'reference_number': 'CC-SAVED'};
  }

  @override
  Future<void> uploadRequestPhoto(
    int requestId, {
    required String path,
    required String key,
    required String caption,
  }) async {
    uploads.add((requestId, key));
    if (uploads.length == 1) throw TimeoutException('Upload interrupted');
  }
}
