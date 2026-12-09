import 'package:material_ui/material_ui.dart';

import 'campus_theme.dart';
import 'campuscare_api.dart';
import 'new_request_page.dart';
import 'request_draft.dart';

export 'campuscare_api.dart';

void main() => runApp(const CampusCareApp());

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
  RequestDraftStore? draftStore;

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
                final accountId = profile?['id'];
                if (accountId is! int) return;
                draftStore ??= RequestDraftStore(
                  accountId: accountId,
                  apiBase: apiBase,
                );
                final reference = await Navigator.push<String>(
                  context,
                  MaterialPageRoute<String>(
                    builder: (_) => NewRequestPage(
                      api: widget.api,
                      accountId: accountId,
                      draftStore: draftStore,
                    ),
                  ),
                );
                if (!context.mounted || reference == null) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Request $reference submitted.')),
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
