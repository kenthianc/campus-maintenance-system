import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

const apiBase = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:8000/api',
);

class ApiRequestError implements Exception {
  const ApiRequestError(this.statusCode, this.message);

  final int statusCode;
  final String message;

  @override
  String toString() => message;
}

class ApiConnectionError implements Exception {
  const ApiConnectionError(this.message);

  final String message;

  @override
  String toString() => message;
}

class RequestPage {
  const RequestPage(this.items, this.next);

  final List<Map<String, dynamic>> items;
  final String? next;
}

class CampusCareApi {
  CampusCareApi({http.Client? client, FlutterSecureStorage? storage})
    : client = client ?? http.Client(),
      storage = storage ?? const FlutterSecureStorage();

  final http.Client client;
  final FlutterSecureStorage storage;
  String? access;
  String? refreshToken;
  Map<String, dynamic>? cachedProfile;
  void Function()? onSessionExpired;
  int _session = 0;
  Future<void>? _refresh;
  Future<Map<String, dynamic>>? _profileRequest;
  Future<void> _storageWrites = Future.value();
  final _catalog = <String, Future<List<dynamic>>>{};
  String get _profileKey => 'profile:$apiBase';

  Future<void> registerRequester(String username, String password) async {
    final response = await _network(
      client.post(
        Uri.parse('$apiBase/auth/register/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'username': username, 'password': password}),
      ),
    );
    _decode(response);
  }

  Future<void> signIn(String username, String password) async {
    final response = await _network(
      client.post(
        Uri.parse('$apiBase/auth/token/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'username': username, 'password': password}),
      ),
    );
    if (response.statusCode == 401) {
      throw const ApiRequestError(401, 'Invalid username or password');
    }
    final data = _decode(response) as Map<String, dynamic>;
    _resetSession();
    access = data['access'] as String;
    refreshToken = data['refresh'] as String;
    await _store({
      'access': access,
      'refresh': refreshToken,
      _profileKey: null,
    });
  }

  Future<bool> restore() async {
    final saved = await Future.wait([
      storage.read(key: 'access'),
      storage.read(key: 'refresh'),
      storage.read(key: _profileKey),
    ]);
    access = saved[0];
    refreshToken = saved[1];
    if (access == null && refreshToken == null) return false;
    try {
      if (saved[2] case final String profile) {
        if (jsonDecode(profile) case {
          'id': final int id,
          'role': final String role,
        }) {
          cachedProfile = {'id': id, 'role': role};
        }
      }
    } on FormatException {
      // A malformed cached profile can be fetched again after reconnecting.
    }
    return true;
  }

  Future<void> signOut() async {
    _resetSession();
    access = null;
    refreshToken = null;
    await _store({'access': null, 'refresh': null, _profileKey: null});
  }

  void _resetSession() {
    _session++;
    cachedProfile = null;
    _refresh = null;
    _profileRequest = null;
    _catalog.clear();
  }

  Future<void> _store(Map<String, String?> values) {
    final write = _storageWrites.then((_) async {
      for (final entry in values.entries) {
        final value = entry.value;
        if (value == null) {
          await storage.delete(key: entry.key);
        } else {
          await storage.write(key: entry.key, value: value);
        }
      }
    });
    _storageWrites = write.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return write;
  }

  Future<Map<String, dynamic>> getProfile() {
    final session = _session;
    return _profileRequest ??= _fetchProfile(session).whenComplete(() {
      if (session == _session) _profileRequest = null;
    });
  }

  Future<Map<String, dynamic>> _fetchProfile(int session) async {
    final profile = await get('/me/') as Map<String, dynamic>;
    if (session == _session) {
      cachedProfile = {'id': profile['id'], 'role': profile['role']};
      await _store({_profileKey: jsonEncode(cachedProfile)});
    }
    return profile;
  }

  Future<dynamic> get(String path) => send('GET', path);
  Future<dynamic> post(String path, Map<String, dynamic> body) =>
      send('POST', path, body);

  Future<RequestPage> getRequestPage([String? next]) =>
      _getPage(next ?? '/requests/?summary=1');

  Future<RequestPage> getNotificationPage([String? next]) =>
      _getPage(next ?? '/notifications/');

  Future<RequestPage> _getPage(String path) async {
    final page = await get(path) as Map<String, dynamic>;
    return RequestPage(
      (page['results'] as List<dynamic>).cast<Map<String, dynamic>>(),
      _nextPath(page['next'] as String?),
    );
  }

  String? _nextPath(String? next) {
    if (next == null) return null;
    final uri = Uri.parse(next);
    final prefix = Uri.parse(apiBase).path;
    if (!uri.path.startsWith('$prefix/')) {
      throw const FormatException('The server returned an invalid page link.');
    }
    return '${uri.path.substring(prefix.length)}${uri.hasQuery ? '?${uri.query}' : ''}';
  }

  Future<List<dynamic>> getCatalog(String path, {bool refresh = false}) {
    final cached = _catalog[path];
    if (!refresh && cached != null) return cached;
    final pending = getAll(path);
    _catalog[path] = pending;
    return pending.onError((Object error, StackTrace trace) {
      if (identical(_catalog[path], pending)) _catalog.remove(path);
      Error.throwWithStackTrace(error, trace);
    });
  }

  Future<List<dynamic>> getAll(String path) async {
    final items = <dynamic>[];
    String? next = path;
    while (next != null) {
      final page = await get(next) as Map<String, dynamic>;
      items.addAll(page['results'] as List<dynamic>);
      next = _nextPath(page['next'] as String?);
    }
    return items;
  }

  Future<dynamic> send(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async =>
      _decode(await _authorizedRequest(() => request(method, path, body)));

  Future<Map<String, dynamic>> submitRequest(
    Map<String, dynamic> body,
    String key,
  ) async {
    final response = await _authorizedRequest(
      () => client.post(
        Uri.parse('$apiBase/requests/'),
        headers: {
          'Authorization': 'Bearer $access',
          'Content-Type': 'application/json',
          'Idempotency-Key': key,
        },
        body: jsonEncode(body),
      ),
      timeout: const Duration(seconds: 20),
    );
    return _decode(response) as Map<String, dynamic>;
  }

  Future<void> uploadRequestPhoto(
    int requestId, {
    required String path,
    required String key,
    required String caption,
  }) async {
    final response = await _authorizedRequest(() async {
      final upload = http.MultipartRequest(
        'POST',
        Uri.parse('$apiBase/requests/$requestId/attachments/'),
      );
      upload.headers.addAll({
        'Authorization': 'Bearer $access',
        'Idempotency-Key': key,
      });
      if (caption.isNotEmpty) upload.fields['caption'] = caption;
      upload.files.add(await http.MultipartFile.fromPath('file', path));
      return http.Response.fromStream(await client.send(upload));
    }, timeout: const Duration(seconds: 45));
    _decode(response);
  }

  Future<Uint8List> loadEvidencePhoto(int requestId, int attachmentId) async {
    final response = await _authorizedRequest(
      () => request(
        'GET',
        '/requests/$requestId/attachments/$attachmentId/download/',
        null,
      ),
    );
    if (response.statusCode != 200) _decode(response);
    return response.bodyBytes;
  }

  Future<Uint8List> loadProfilePhoto() async {
    final response = await _authorizedRequest(
      () => request('GET', '/me/photo/', null),
    );
    if (response.statusCode != 200) _decode(response);
    return response.bodyBytes;
  }

  Future<Uint8List> saveProfilePhoto(Uint8List bytes, String filename) async {
    final response = await _authorizedRequest(() async {
      final upload = http.MultipartRequest(
        'PUT',
        Uri.parse('$apiBase/me/photo/'),
      );
      upload.headers['Authorization'] = 'Bearer $access';
      upload.files.add(
        http.MultipartFile.fromBytes('photo', bytes, filename: filename),
      );
      return http.Response.fromStream(await client.send(upload));
    }, timeout: const Duration(seconds: 45));
    if (response.statusCode != 200) _decode(response);
    return response.bodyBytes;
  }

  Future<http.Response> _authorizedRequest(
    Future<http.Response> Function() send, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final session = _session;
    final sentToken = access;
    var response = await _network(send(), timeout: timeout);
    if (response.statusCode != 401 || session != _session) return response;
    if (sentToken == access && refreshToken != null) {
      await (_refresh ??= _refreshAccess(session).whenComplete(() {
        if (session == _session) _refresh = null;
      }));
    }
    if (session != _session) return response;
    if (access != null && access != sentToken) {
      response = await _network(send(), timeout: timeout);
    }
    if (response.statusCode == 401 &&
        session == _session &&
        (access != null || refreshToken != null)) {
      await signOut();
      if (_session == session + 1) onSessionExpired?.call();
    }
    return response;
  }

  Future<void> _refreshAccess(int session) async {
    final response = await _network(
      client.post(
        Uri.parse('$apiBase/auth/token/refresh/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'refresh': refreshToken}),
      ),
    );
    if (session != _session || response.statusCode == 401) return;
    final data = _decode(response) as Map<String, dynamic>;
    access = data['access'] as String;
    refreshToken = data['refresh'] as String? ?? refreshToken;
    await _store({'access': access, 'refresh': refreshToken});
  }

  Future<http.Response> _network(
    Future<http.Response> pending, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    try {
      return await pending.timeout(timeout);
    } on TimeoutException {
      throw const ApiConnectionError(
        'The connection timed out. Try again when you’re connected.',
      );
    } on http.ClientException {
      throw const ApiConnectionError(
        'Could not reach CampusCare. Check your connection and try again.',
      );
    }
  }

  dynamic _decode(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiRequestError(response.statusCode, _errorMessage(response));
    }
    return jsonDecode(response.body);
  }

  String _errorMessage(http.Response response) {
    if (response.statusCode >= 500) {
      return 'CampusCare is temporarily unavailable. Try again shortly.';
    }
    try {
      final payload = jsonDecode(response.body);
      if (payload is Map<String, dynamic>) {
        final detail = payload['detail'];
        if (detail is String && detail.isNotEmpty) return detail;
        if (payload.isNotEmpty) {
          return payload.entries
              .map((entry) => '${entry.key}: ${entry.value}')
              .join('; ');
        }
      }
    } on FormatException {
      // Malformed or non-JSON responses use the HTTP status fallback.
    }
    return 'Request failed (${response.statusCode})';
  }

  Future<http.Response> request(
    String method,
    String path,
    Map<String, dynamic>? body,
  ) {
    final uri = Uri.parse('$apiBase$path');
    final headers = {
      'Authorization': 'Bearer $access',
      'Content-Type': 'application/json',
    };
    return method == 'POST'
        ? client.post(uri, headers: headers, body: jsonEncode(body))
        : client.get(uri, headers: headers);
  }
}
