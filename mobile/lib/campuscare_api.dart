import 'dart:convert';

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

class CampusCareApi {
  CampusCareApi({http.Client? client, FlutterSecureStorage? storage})
    : client = client ?? http.Client(),
      storage = storage ?? const FlutterSecureStorage();

  final http.Client client;
  final FlutterSecureStorage storage;
  String? access;
  String? refreshToken;

  Future<void> signIn(String username, String password) async {
    final response = await client.post(
      Uri.parse('$apiBase/auth/token/'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'username': username, 'password': password}),
    );
    if (response.statusCode != 200) {
      throw Exception('Invalid username or password');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    access = data['access'] as String;
    refreshToken = data['refresh'] as String;
    await storage.write(key: 'access', value: access);
    await storage.write(key: 'refresh', value: refreshToken);
  }

  Future<bool> restore() async {
    access = await storage.read(key: 'access');
    refreshToken = await storage.read(key: 'refresh');
    if (access == null) return false;
    try {
      await get('/me/');
      return true;
    } catch (_) {
      await signOut();
      return false;
    }
  }

  Future<void> signOut() async {
    access = null;
    refreshToken = null;
    await storage.delete(key: 'access');
    await storage.delete(key: 'refresh');
  }

  Future<dynamic> get(String path) => send('GET', path);
  Future<dynamic> post(String path, Map<String, dynamic> body) =>
      send('POST', path, body);

  Future<List<dynamic>> getAll(String path) async {
    final items = <dynamic>[];
    String? next = path;
    while (next != null) {
      final page = await get(next) as Map<String, dynamic>;
      items.addAll(page['results'] as List<dynamic>);
      final nextUrl = page['next'] as String?;
      if (nextUrl == null) {
        next = null;
      } else {
        final uri = Uri.parse(nextUrl);
        next =
            '${uri.path.substring('/api'.length)}${uri.hasQuery ? '?${uri.query}' : ''}';
      }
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

  Future<http.Response> _authorizedRequest(
    Future<http.Response> Function() send, {
    Duration? timeout,
  }) async {
    Future<http.Response> withTimeout(Future<http.Response> result) =>
        timeout == null ? result : result.timeout(timeout);

    var response = await withTimeout(send());
    if (response.statusCode == 401 && refreshToken != null) {
      final refreshed = await withTimeout(
        client.post(
          Uri.parse('$apiBase/auth/token/refresh/'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'refresh': refreshToken}),
        ),
      );
      if (refreshed.statusCode == 200) {
        access =
            (jsonDecode(refreshed.body) as Map<String, dynamic>)['access']
                as String;
        await storage.write(key: 'access', value: access);
        response = await withTimeout(send());
      }
    }
    return response;
  }

  dynamic _decode(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiRequestError(response.statusCode, _errorMessage(response));
    }
    return jsonDecode(response.body);
  }

  String _errorMessage(http.Response response) {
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
