import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'campus_theme.dart';

const apiBase = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:8000/api',
);

void main() => runApp(const CampusCareApp());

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
  ]) async {
    var response = await request(method, path, body);
    if (response.statusCode == 401 && refreshToken != null) {
      final refreshed = await client.post(
        Uri.parse('$apiBase/auth/token/refresh/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'refresh': refreshToken}),
      );
      if (refreshed.statusCode == 200) {
        access =
            (jsonDecode(refreshed.body) as Map<String, dynamic>)['access']
                as String;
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
      if (mounted) {
        setState(() {
          signedIn = value;
          loading = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'CampusCare',
    theme: campusTheme(),
    home: loading
        ? const Scaffold(
            body: Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Restoring session',
              ),
            ),
          )
        : signedIn
        ? RequestListPage(
            api: api,
            onSignOut: () => setState(() => signedIn = false),
          )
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
  final formKey = GlobalKey<FormState>();
  final username = TextEditingController();
  final password = TextEditingController();
  String? error;
  bool busy = false;

  @override
  void dispose() {
    username.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || !validateCampusForm(formKey.currentState!)) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.signIn(username.text.trim(), password.text);
      widget.onSignIn();
    } catch (exception) {
      if (mounted) {
        setState(
          () => error = exception.toString().replaceFirst('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: CampusContent(
      maxWidth: 480,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              Icons.home_repair_service_outlined,
              size: 36,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              'CampusCare',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            const Text(
              'Sign in with your campus account to manage maintenance requests.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: AutofillGroup(
                  child: Form(
                    key: formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: username,
                          readOnly: busy,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.username],
                          decoration: const InputDecoration(
                            labelText: 'Username',
                          ),
                          validator: (value) => value!.trim().isEmpty
                              ? 'Enter your username'
                              : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: password,
                          readOnly: busy,
                          obscureText: true,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.password],
                          onFieldSubmitted: (_) => submit(),
                          decoration: const InputDecoration(
                            labelText: 'Password',
                          ),
                          validator: (value) =>
                              value!.isEmpty ? 'Enter your password' : null,
                        ),
                        if (error != null) ...[
                          const SizedBox(height: 16),
                          RequestNotice(
                            title: 'Could not sign in',
                            message: error!,
                            isError: true,
                          ),
                        ],
                        const SizedBox(height: 24),
                        FilledButton(
                          onPressed: busy ? null : submit,
                          child: Text(busy ? 'Signing in…' : 'Sign in'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class RequestListPage extends StatefulWidget {
  const RequestListPage({
    super.key,
    required this.api,
    required this.onSignOut,
  });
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
  bool refreshing = false;

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    if (!mounted || refreshing) return;
    setState(() {
      refreshing = true;
      loading = profile == null;
      error = null;
    });
    try {
      final user = await widget.api.get('/me/') as Map<String, dynamic>;
      final page = await widget.api.getAll('/requests/');
      if (mounted) {
        setState(() {
          profile = user;
          requests = page;
        });
      }
    } catch (exception) {
      if (mounted) {
        setState(
          () => error = exception.toString().replaceFirst('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
          refreshing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isRequester = profile?['role'] == 'requester';
    final isTechnician = profile?['role'] == 'technician';
    return Scaffold(
      appBar: AppBar(
        title: const Text('CampusCare'),
        actions: [
          IconButton(
            onPressed: refreshing ? null : reload,
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            onPressed: () async {
              await widget.api.signOut();
              if (mounted) widget.onSignOut();
            },
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: loading
          ? const Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Loading requests',
              ),
            )
          : CampusContent(
              child: Column(
                children: [
                  if (refreshing)
                    const LinearProgressIndicator(
                      semanticsLabel: 'Refreshing requests',
                    ),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: reload,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                          16,
                          16,
                          16,
                          isRequester ? 96 : 24,
                        ),
                        children: [
                          Text(
                            isTechnician
                                ? 'Assigned requests'
                                : isRequester
                                ? 'My requests'
                                : 'Maintenance requests',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 16),
                          if (error != null) ...[
                            RequestNotice(
                              title: 'Could not load requests',
                              message: error!,
                              isError: true,
                              action: OutlinedButton(
                                onPressed: reload,
                                child: const Text('Retry'),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (requests.isEmpty && error == null)
                            RequestNotice(
                              title: isTechnician
                                  ? 'No assigned requests'
                                  : 'No requests yet',
                              message: isTechnician
                                  ? 'Refresh to check for newly assigned work.'
                                  : isRequester
                                  ? 'Use New request to report a maintenance issue.'
                                  : 'Submitted requests will appear here.',
                            ),
                          for (final item in requests)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Card(
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                  ),
                                  title: Text(
                                    item['title'] as String,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyLarge,
                                  ),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item['reference_number'] as String,
                                        ),
                                        const SizedBox(height: 8),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 8,
                                          children: [
                                            RequestBadge(
                                              value: item['status'] as String,
                                            ),
                                            if (isTechnician &&
                                                item['priority'] is String)
                                              RequestBadge(
                                                value:
                                                    item['priority'] as String,
                                                label:
                                                    '${requestLabel(item['priority'] as String)} priority',
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute<void>(
                                      builder: (_) => RequestDetailPage(
                                        api: widget.api,
                                        request: item as Map<String, dynamic>,
                                        userRole:
                                            profile?['role'] as String? ?? '',
                                      ),
                                    ),
                                  ).then((_) => reload()),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
      floatingActionButton: isRequester
          ? FloatingActionButton.extended(
              onPressed: () async {
                final submitted = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute<bool>(
                    builder: (_) => NewRequestPage(api: widget.api),
                  ),
                );
                if (!context.mounted || submitted != true) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Request submitted.')),
                );
                await reload();
              },
              icon: const Icon(Icons.add),
              label: const Text('New request'),
            )
          : null,
    );
  }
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

  Future<void> changeStatus(String newStatus) async {
    final oldLabel = requestLabel(status);
    final newLabel = requestLabel(newStatus);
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

    setState(() {
      updatingStatus = true;
      actionError = null;
    });
    try {
      final updated = await widget.api.post(
        '/requests/${request['id']}/transition/',
        {'status': newStatus},
      ) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() => request = updated);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Request marked $newLabel.')));
    } catch (exception) {
      if (!mounted) return;
      final message = exception.toString().replaceFirst('Exception: ', '');
      setState(() => actionError = message);
    } finally {
      if (mounted) setState(() => updatingStatus = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canStartWork =
        widget.userRole == 'technician' &&
        (status == 'assigned' || status == 'on_hold');
    final canPutOnHold =
        widget.userRole == 'technician' &&
        (status == 'assigned' || status == 'in_progress');
    final canResolve =
        widget.userRole == 'technician' && status == 'in_progress';

    return Scaffold(
      appBar: AppBar(title: Text(request['reference_number'] as String)),
      body: CampusContent(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                request['title'] as String,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  RequestBadge(
                    value: status,
                    label: 'Status: ${requestLabel(status)}',
                  ),
                  RequestBadge(
                    value: request['priority'] as String,
                    label:
                        '${requestLabel(request['priority'] as String)} priority',
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Issue details',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        request['description'] as String,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ],
                  ),
                ),
              ),
              if (canStartWork || canPutOnHold || canResolve) ...[
                const SizedBox(height: 24),
                Text(
                  'Technician actions',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (canStartWork)
                      FilledButton(
                        onPressed: updatingStatus
                            ? null
                            : () => changeStatus('in_progress'),
                        child: const Text('Start work'),
                      ),
                    if (canPutOnHold)
                      OutlinedButton(
                        onPressed: updatingStatus
                            ? null
                            : () => changeStatus('on_hold'),
                        child: const Text('Put on hold'),
                      ),
                    if (canResolve)
                      FilledButton(
                        onPressed: updatingStatus
                            ? null
                            : () => changeStatus('resolved'),
                        child: const Text('Mark resolved'),
                      ),
                  ],
                ),
                if (updatingStatus)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: LinearProgressIndicator(
                      semanticsLabel: 'Saving request status',
                    ),
                  ),
                if (actionError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: RequestNotice(
                      title: 'Could not update request',
                      message: actionError!,
                      isError: true,
                    ),
                  ),
              ],
              const SizedBox(height: 24),
              Text(
                'Status history',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if ((request['status_history'] as List<dynamic>).isEmpty)
                        const Text('No status updates recorded.'),
                      for (final entry
                          in request['status_history'] as List<dynamic>)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              RequestBadge(
                                value: entry['new_status'] as String,
                              ),
                              if (DateTime.tryParse(
                                    entry['changed_at']?.toString() ?? '',
                                  )
                                  case final timestamp?)
                                Text(
                                  _historyTime(context, timestamp.toLocal()),
                                ),
                              if ((entry['notes'] as String?)?.isNotEmpty ==
                                  true)
                                Text(entry['notes'] as String),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _historyTime(BuildContext context, DateTime date) {
    final format = MaterialLocalizations.of(context);
    final time = format.formatTimeOfDay(TimeOfDay.fromDateTime(date));
    return '${format.formatMediumDate(date)} · $time';
  }
}

class NewRequestPage extends StatefulWidget {
  const NewRequestPage({super.key, required this.api});
  final CampusCareApi api;
  @override
  State<NewRequestPage> createState() => _NewRequestPageState();
}

class _NewRequestPageState extends State<NewRequestPage> {
  final formKey = GlobalKey<FormState>();
  final title = TextEditingController();
  final description = TextEditingController();
  List<dynamic> facilities = [];
  List<dynamic> categories = [];
  int? facility;
  int? category;
  String? error;
  String? catalogError;
  bool loadingCatalog = true;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loadingCatalog = true;
      catalogError = null;
    });
    try {
      final facilityPage = await widget.api.getAll('/facilities/');
      final categoryPage = await widget.api.getAll('/categories/');
      if (mounted) {
        setState(() {
          facilities = facilityPage;
          categories = categoryPage;
          loadingCatalog = false;
        });
      }
    } catch (exception) {
      if (mounted) {
        setState(() {
          catalogError = exception.toString().replaceFirst('Exception: ', '');
          loadingCatalog = false;
        });
      }
    }
  }

  Future<void> submit() async {
    if (busy ||
        loadingCatalog ||
        catalogError != null ||
        !validateCampusForm(formKey.currentState!)) {
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.post('/requests/', {
        'title': title.text.trim(),
        'description': description.text.trim(),
        'facility': facility,
        'category': category,
      });
      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (exception) {
      if (mounted) {
        setState(
          () => error = exception.toString().replaceFirst('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('New request')),
    body: CampusContent(
      maxWidth: 480,
      child: Form(
        key: formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Location and category',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            if (loadingCatalog)
              const LinearProgressIndicator(
                semanticsLabel: 'Loading facilities and categories',
              ),
            if (catalogError != null)
              RequestNotice(
                title: 'Could not load facilities or categories',
                message: catalogError!,
                isError: true,
                action: OutlinedButton(
                  onPressed: load,
                  child: const Text('Retry'),
                ),
              ),
            if (!loadingCatalog &&
                catalogError == null &&
                (facilities.isEmpty || categories.isEmpty))
              RequestNotice(
                title: 'Request options unavailable',
                message: 'A facility and category are required before you can submit.',
                action: OutlinedButton(
                  onPressed: load,
                  child: const Text('Reload options'),
                ),
              ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: facility,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Facility'),
              items: [
                for (final item in facilities)
                  DropdownMenuItem(
                    value: item['id'] as int,
                    child: Text(
                      item['name'] as String,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              validator: (value) => value == null ? 'Select a facility' : null,
              onChanged: busy || loadingCatalog || catalogError != null
                  ? null
                  : (value) => facility = value,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<int>(
              initialValue: category,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Category'),
              items: [
                for (final item in categories)
                  DropdownMenuItem(
                    value: item['id'] as int,
                    child: Text(
                      item['name'] as String,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              validator: (value) => value == null ? 'Select a category' : null,
              onChanged: busy || loadingCatalog || catalogError != null
                  ? null
                  : (value) => category = value,
            ),
            const SizedBox(height: 24),
            Text(
              'Issue details',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: title,
              readOnly: busy,
              textInputAction: TextInputAction.next,
              validator: (value) =>
                  value!.trim().isEmpty ? 'Enter an issue title' : null,
              decoration: const InputDecoration(labelText: 'Issue title'),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: description,
              readOnly: busy,
              minLines: 3,
              maxLines: 5,
              validator: (value) =>
                  value!.trim().isEmpty ? 'Describe the issue' : null,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
            if (error != null) ...[
              const SizedBox(height: 16),
              RequestNotice(
                title: 'Could not submit request',
                message: error!,
                isError: true,
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed:
                  busy ||
                      loadingCatalog ||
                      catalogError != null ||
                      facilities.isEmpty ||
                      categories.isEmpty
                  ? null
                  : submit,
              child: Text(busy ? 'Submitting request…' : 'Submit request'),
            ),
          ],
        ),
      ),
    ),
  );
}
