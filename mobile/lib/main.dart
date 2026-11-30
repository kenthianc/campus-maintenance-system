import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

const apiBase = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:8000/api');

void main() => runApp(const CampusCareApp());

class CampusCareApi {
  CampusCareApi({http.Client? client, FlutterSecureStorage? storage})
      : client = client ?? http.Client(), storage = storage ?? const FlutterSecureStorage();

  final http.Client client;
  final FlutterSecureStorage storage;
  String? access;
  String? refreshToken;

  Future<void> signIn(String username, String password) async {
    final response = await client.post(Uri.parse('$apiBase/auth/token/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'username': username, 'password': password}));
    if (response.statusCode != 200) throw Exception('Invalid username or password');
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
  Future<dynamic> post(String path, Map<String, dynamic> body) => send('POST', path, body);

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
        next = '${uri.path.substring('/api'.length)}${uri.hasQuery ? '?${uri.query}' : ''}';
      }
    }
    return items;
  }

  Future<dynamic> send(String method, String path, [Map<String, dynamic>? body]) async {
    var response = await request(method, path, body);
    if (response.statusCode == 401 && refreshToken != null) {
      final refreshed = await client.post(Uri.parse('$apiBase/auth/token/refresh/'),
          headers: {'Content-Type': 'application/json'}, body: jsonEncode({'refresh': refreshToken}));
      if (refreshed.statusCode == 200) {
        access = (jsonDecode(refreshed.body) as Map<String, dynamic>)['access'] as String;
        await storage.write(key: 'access', value: access);
        response = await request(method, path, body);
      }
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(_errorMessage(response));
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

  Future<http.Response> request(String method, String path, Map<String, dynamic>? body) {
    final uri = Uri.parse('$apiBase$path');
    final headers = {'Authorization': 'Bearer $access', 'Content-Type': 'application/json'};
    return method == 'POST'
        ? client.post(uri, headers: headers, body: jsonEncode(body))
        : client.get(uri, headers: headers);
  }
}

class CampusCareApp extends StatefulWidget {
  const CampusCareApp({super.key, this.api});
  final CampusCareApi? api;
  @override
  State<CampusCareApp> createState() => _CampusCareAppState();
}

class _CampusCareAppState extends State<CampusCareApp> {
  late final api = widget.api ?? CampusCareApi();
  bool loading = true;
  bool signedIn = false;

  @override
  void initState() {
    super.initState();
    api.restore().then((value) {
      if (mounted) setState(() { signedIn = value; loading = false; });
    });
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'CampusCare',
        theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff156a78))),
        home: loading
            ? const Scaffold(body: Center(child: CircularProgressIndicator()))
            : signedIn
                ? RequestListPage(api: api, onSignOut: () => setState(() => signedIn = false))
                : SignInPage(api: api, onSignIn: () => setState(() => signedIn = true)),
      );
}

class SignInPage extends StatefulWidget {
  const SignInPage({super.key, required this.api, required this.onSignIn});
  final CampusCareApi api;
  final VoidCallback onSignIn;
  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final username = TextEditingController();
  final password = TextEditingController();
  String? error;
  bool busy = false;

  @override
  void dispose() { username.dispose(); password.dispose(); super.dispose(); }

  Future<void> submit() async {
    setState(() { busy = true; error = null; });
    try {
      await widget.api.signIn(username.text.trim(), password.text);
      widget.onSignIn();
    } catch (exception) {
      if (mounted) setState(() => error = exception.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(padding: const EdgeInsets.all(24), child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('CampusCare', style: Theme.of(context).textTheme.headlineLarge),
              const SizedBox(height: 8),
              const Text('Campus maintenance requests'),
              const SizedBox(height: 24),
              TextField(controller: username, decoration: const InputDecoration(labelText: 'Username')),
              const SizedBox(height: 12),
              TextField(controller: password, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
              if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              const SizedBox(height: 20),
              FilledButton(onPressed: busy ? null : submit, child: const Text('Sign in')),
            ],
          )),
        )),
      );
}

class RequestListPage extends StatefulWidget {
  const RequestListPage({super.key, required this.api, required this.onSignOut});
  final CampusCareApi api;
  final VoidCallback onSignOut;
  @override
  State<RequestListPage> createState() => _RequestListPageState();
}

class _RequestListPageState extends State<RequestListPage> {
  Map<String, dynamic>? profile;
  List<dynamic> requests = [];
  String? error;
  bool loading = true;

  @override
  void initState() { super.initState(); reload(); }

  Future<void> reload() async {
    setState(() { loading = true; error = null; });
    try {
      final user = await widget.api.get('/me/') as Map<String, dynamic>;
      final page = await widget.api.getAll('/requests/');
      if (mounted) setState(() { profile = user; requests = page; });
    } catch (exception) {
      if (mounted) setState(() => error = exception.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('CampusCare'), actions: [
          IconButton(onPressed: reload, tooltip: 'Refresh', icon: const Icon(Icons.refresh)),
          IconButton(onPressed: () async { await widget.api.signOut(); widget.onSignOut(); },
              tooltip: 'Sign out', icon: const Icon(Icons.logout)),
        ]),
        body: loading ? const Center(child: CircularProgressIndicator())
            : error != null ? Center(child: Text(error!))
            : RefreshIndicator(onRefresh: reload, child: ListView(padding: const EdgeInsets.all(16), children: [
                Text('Hello, ${profile?['first_name']?.toString().isNotEmpty == true ? profile!['first_name'] : profile?['username']}',
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 8),
                Text(profile?['role'] == 'technician' ? 'Your assigned requests' : 'Maintenance requests'),
                const SizedBox(height: 16),
                if (requests.isEmpty) const ListTile(title: Text('No requests yet')),
                for (final item in requests) Card(child: ListTile(
                  title: Text(item['title'] as String),
                  subtitle: Text('${item['reference_number']} · ${item['status']}'),
                  onTap: () => Navigator.push(context, MaterialPageRoute<void>(
                    builder: (_) => RequestDetailPage(
                      api: widget.api,
                      request: item as Map<String, dynamic>,
                      userRole: profile?['role'] as String? ?? '',
                    ),
                  )).then((_) => reload()),
                )),
              ])),
        floatingActionButton: profile?['role'] == 'requester' ? FloatingActionButton.extended(
          onPressed: () => Navigator.push(context, MaterialPageRoute<void>(
            builder: (_) => NewRequestPage(api: widget.api),
          )).then((_) => reload()),
          icon: const Icon(Icons.add), label: const Text('New request'),
        ) : null,
      );
}

class RequestDetailPage extends StatefulWidget {
  const RequestDetailPage({
    super.key,
    required this.api,
    required this.request,
    required this.userRole,
  });
  final CampusCareApi api;
  final Map<String, dynamic> request;
  final String userRole;

  @override
  State<RequestDetailPage> createState() => _RequestDetailPageState();
}

class _RequestDetailPageState extends State<RequestDetailPage> {
  late Map<String, dynamic> request = widget.request;
  bool updatingStatus = false;
  String? actionError;

  String get status => request['status'] as String;

  String statusLabel(String value) => switch (value) {
        'assigned' => 'Assigned',
        'in_progress' => 'In progress',
        'on_hold' => 'On hold',
        'resolved' => 'Resolved',
        _ => value,
      };

  Future<void> changeStatus(String newStatus) async {
    final oldLabel = statusLabel(status);
    final newLabel = statusLabel(newStatus);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('$newLabel request?'),
        content: Text('Change status from $oldLabel to $newLabel?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() { updatingStatus = true; actionError = null; });
    try {
      final updated = await widget.api.post(
        '/requests/${request['id']}/transition/',
        {'status': newStatus},
      ) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() => request = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Request marked $newLabel.')),
      );
    } catch (exception) {
      if (!mounted) return;
      final message = exception.toString().replaceFirst('Exception: ', '');
      setState(() => actionError = message);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update request: $message')),
      );
    } finally {
      if (mounted) setState(() => updatingStatus = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canStartWork = widget.userRole == 'technician' &&
        (status == 'assigned' || status == 'on_hold');
    final canPutOnHold = widget.userRole == 'technician' &&
        (status == 'assigned' || status == 'in_progress');
    final canResolve = widget.userRole == 'technician' && status == 'in_progress';

    return Scaffold(
      appBar: AppBar(title: Text(request['reference_number'] as String)),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Text(request['title'] as String, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        Text('Status: ${statusLabel(status)}'),
        Text('Priority: ${request['priority']}'),
        const SizedBox(height: 20),
        Text(request['description'] as String),
        if (canStartWork || canPutOnHold || canResolve) ...[
          const SizedBox(height: 24),
          Text('Technician actions', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (canStartWork)
              FilledButton(
                onPressed: updatingStatus ? null : () => changeStatus('in_progress'),
                child: const Text('Start work'),
              ),
            if (canPutOnHold)
              OutlinedButton(
                onPressed: updatingStatus ? null : () => changeStatus('on_hold'),
                child: const Text('Put on hold'),
              ),
            if (canResolve)
              FilledButton(
                onPressed: updatingStatus ? null : () => changeStatus('resolved'),
                child: const Text('Mark resolved'),
              ),
          ]),
          if (updatingStatus) const LinearProgressIndicator(),
          if (actionError != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                actionError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
        const SizedBox(height: 24),
        Text('Status history', style: Theme.of(context).textTheme.titleMedium),
        for (final entry in request['status_history'] as List<dynamic>)
          ListTile(
            title: Text(entry['new_status'] as String),
            subtitle: Text(entry['notes'] as String),
          ),
      ]),
    );
  }
}

class NewRequestPage extends StatefulWidget {
  const NewRequestPage({super.key, required this.api});
  final CampusCareApi api;
  @override
  State<NewRequestPage> createState() => _NewRequestPageState();
}

class _NewRequestPageState extends State<NewRequestPage> {
  final title = TextEditingController();
  final description = TextEditingController();
  List<dynamic> facilities = [];
  List<dynamic> categories = [];
  int? facility;
  int? category;
  String? error;
  bool busy = false;

  @override
  void initState() { super.initState(); load(); }
  @override
  void dispose() { title.dispose(); description.dispose(); super.dispose(); }

  Future<void> load() async {
    try {
      final facilityPage = await widget.api.getAll('/facilities/');
      final categoryPage = await widget.api.getAll('/categories/');
      if (mounted) {
        setState(() {
          facilities = facilityPage;
          categories = categoryPage;
        });
      }
    } catch (exception) {
      if (mounted) setState(() => error = exception.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> submit() async {
    if (title.text.trim().isEmpty || description.text.trim().isEmpty || facility == null || category == null) {
      setState(() => error = 'Complete every field before submitting.');
      return;
    }
    setState(() { busy = true; error = null; });
    try {
      await widget.api.post('/requests/', {
        'title': title.text.trim(), 'description': description.text.trim(),
        'facility': facility, 'category': category,
      });
      if (mounted) {
        Navigator.pop(context);
      }
    } catch (exception) {
      if (mounted) setState(() => error = exception.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('New request')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      DropdownButtonFormField<int>(initialValue: facility,
        decoration: const InputDecoration(labelText: 'Facility'),
        items: [for (final item in facilities) DropdownMenuItem(
          value: item['id'] as int, child: Text(item['name'] as String))],
        onChanged: (value) => setState(() => facility = value)),
      DropdownButtonFormField<int>(initialValue: category,
        decoration: const InputDecoration(labelText: 'Category'),
        items: [for (final item in categories) DropdownMenuItem(
          value: item['id'] as int, child: Text(item['name'] as String))],
        onChanged: (value) => setState(() => category = value)),
      TextField(controller: title, decoration: const InputDecoration(labelText: 'Issue title')),
      TextField(controller: description, maxLines: 4,
          decoration: const InputDecoration(labelText: 'Description')),
      if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      const SizedBox(height: 20),
      FilledButton(onPressed: busy ? null : submit, child: const Text('Submit request')),
    ]),
  );
}
