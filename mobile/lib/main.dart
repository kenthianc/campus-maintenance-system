import 'dart:async';
import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import 'account_form.dart';
import 'campus_theme.dart';
import 'campuscare_api.dart';
import 'new_request_page.dart';
import 'notification_inbox.dart';
import 'profile_page.dart';
import 'requester_registration.dart';
import 'request_draft.dart';
import 'welcome_page.dart';

export 'campuscare_api.dart';

void main() => runApp(const CampusCareApp());

Map<String, dynamic> _requestSummary(Map<String, dynamic> request) => {
  for (final field in ['id', 'title', 'reference_number', 'status', 'priority'])
    field: request[field],
};

class CampusCareApp extends StatefulWidget {
  const CampusCareApp({super.key, this.api});
  final CampusCareApi? api;
  @override
  State<CampusCareApp> createState() => _CampusCareAppState();
}

class _CampusCareAppState extends State<CampusCareApp> {
  static const welcomeKey = 'welcome_completed';
  late final api = widget.api ?? CampusCareApi();
  final navigator = GlobalKey<NavigatorState>();
  final messenger = GlobalKey<ScaffoldMessengerState>();
  bool loading = true;
  bool signedIn = false;
  bool restoreFailed = false;
  bool showWelcome = false;
  bool leavingWelcome = false;
  String? registeredUsername;

  @override
  void initState() {
    super.initState();
    api.onSessionExpired = () {
      if (!mounted) return;
      navigator.currentState?.popUntil((route) => route.isFirst);
      setState(() => signedIn = false);
    };
    unawaited(restoreSession());
  }

  @override
  void dispose() {
    api.onSessionExpired = null;
    super.dispose();
  }

  Future<void> restoreSession() async {
    setState(() {
      loading = true;
      restoreFailed = false;
    });
    try {
      final restored = await api.restore();
      final needsWelcome =
          !restored && await api.storage.read(key: welcomeKey) != 'true';
      if (!mounted) return;
      setState(() {
        signedIn = restored;
        showWelcome = needsWelcome;
      });
    } on Exception {
      if (mounted) setState(() => restoreFailed = true);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> continueFromWelcome({required bool register}) async {
    if (leavingWelcome) return;
    setState(() => leavingWelcome = true);
    try {
      final name = register
          ? await openRequesterRegistration(navigator.currentState!, api)
          : registeredUsername;
      if (!mounted || (register && name == null)) return;
      registeredUsername = name;
      await api.storage.write(key: welcomeKey, value: 'true');
      if (!mounted) return;
      setState(() => showWelcome = false);
      if (name != null) {
        messenger.currentState?.showSnackBar(
          const SnackBar(
            content: Text('Requester account created. Sign in to continue.'),
          ),
        );
      }
    } on Exception {
      if (mounted) {
        messenger.currentState?.showSnackBar(
          const SnackBar(
            content: Text('Could not save your progress. Try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => leavingWelcome = false);
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: navigator,
    scaffoldMessengerKey: messenger,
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
        : restoreFailed
        ? Scaffold(
            body: CampusContent(
              child: Center(
                child: RequestNotice(
                  title: 'Could not open your saved session',
                  message: 'Try again to access CampusCare.',
                  isError: true,
                  action: OutlinedButton(
                    onPressed: restoreSession,
                    child: const Text('Retry'),
                  ),
                ),
              ),
            ),
          )
        : signedIn
        ? RequestListPage(
            api: api,
            onSignOut: () => setState(() => signedIn = false),
          )
        : showWelcome
        ? WelcomePage(
            onSignIn: leavingWelcome
                ? null
                : () => continueFromWelcome(register: false),
            onRegister: leavingWelcome
                ? null
                : () => continueFromWelcome(register: true),
          )
        : SignInPage(
            api: api,
            initialUsername: registeredUsername,
            onSignIn: () => setState(() {
              signedIn = true;
              registeredUsername = null;
            }),
          ),
  );
}

class SignInPage extends StatefulWidget {
  const SignInPage({
    super.key,
    required this.api,
    required this.onSignIn,
    this.initialUsername,
  });
  final CampusCareApi api;
  final VoidCallback onSignIn;
  final String? initialUsername;
  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  Future<void> openRegistration() async {
    final registered = await openRequesterRegistration(
      Navigator.of(context),
      widget.api,
    );
    if (!mounted || registered == null) return;
    setState(() {
      username.text = registered;
      password.clear();
      error = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Requester account created. Sign in to continue.'),
      ),
    );
  }

  final formKey = GlobalKey<FormState>();
  late final username = TextEditingController(text: widget.initialUsername);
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
      if (mounted) widget.onSignIn();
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
  Widget build(BuildContext context) => AccountFormLayout(
    title: 'Welcome back',
    description: 'Sign in to manage campus maintenance requests.',
    child: AutofillGroup(
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: username,
              readOnly: busy,
              autocorrect: false,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.username],
              decoration: const InputDecoration(
                labelText: 'Username',
                prefixIcon: Icon(Icons.person_outline),
              ),
              validator: (value) =>
                  value!.trim().isEmpty ? 'Enter your username' : null,
            ),
            const SizedBox(height: 16),
            AccountPasswordField(
              controller: password,
              readOnly: busy,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              onFieldSubmitted: (_) => submit(),
              validator: (value) =>
                  value!.isEmpty ? 'Enter your password' : null,
            ),
            if (error case final message?) ...[
              const SizedBox(height: 16),
              RequestNotice(
                title: 'Could not sign in',
                message: message,
                isError: true,
              ),
            ],
            const SizedBox(height: 24),
            AccountSubmitButton(
              label: 'Sign in',
              pendingLabel: 'Signing in…',
              busy: busy,
              onPressed: submit,
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: busy ? null : openRegistration,
              child: const Text('Create a requester account'),
            ),
          ],
        ),
      ),
    ),
  );
}

enum _RequesterMenuAction { account, logOut }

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
  final scroll = ScrollController();
  Map<String, dynamic>? profile;
  List<Map<String, dynamic>> requests = [];
  String? nextPage;
  String? error;
  String? profileError;
  String? paginationError;
  bool loading = true;
  bool refreshing = false;
  bool loadingProfile = false;
  bool loadingMore = false;
  int pageGeneration = 0;
  RequestDraftStore? draftStore;

  Future<void> openProfile() async {
    final account = profile;
    if (account == null) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ProfilePage(api: widget.api, initialProfile: account),
      ),
    );
  }

  Future<void> signOut() async {
    await widget.api.signOut();
    if (mounted) widget.onSignOut();
  }

  void openNotifications() {
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (inboxContext) => NotificationInbox(
          api: widget.api,
          openRequest: (id) async {
            final detail =
                await widget.api.get('/requests/$id/') as Map<String, dynamic>;
            if (!inboxContext.mounted) return;
            await Navigator.push<void>(
              inboxContext,
              MaterialPageRoute<void>(
                builder: (_) => RequestDetailPage(
                  api: widget.api,
                  request: detail,
                  userRole: profile?['role'] as String? ?? '',
                  onUpdated: updateRow,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    profile = widget.api.cachedProfile;
    scroll.addListener(onScroll);
    unawaited(loadProfile());
    unawaited(reload());
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  Future<void> loadProfile() async {
    if (loadingProfile) return;
    setState(() {
      loadingProfile = true;
      profileError = null;
    });
    try {
      final user = await widget.api.getProfile();
      if (mounted) setState(() => profile = user);
    } on Exception catch (exception) {
      if (mounted && profile == null) {
        setState(() => profileError = exception.toString());
      }
    } finally {
      if (mounted) setState(() => loadingProfile = false);
    }
  }

  Future<void> reload() async {
    if (refreshing) return;
    if (profile == null) unawaited(loadProfile());
    final generation = ++pageGeneration;
    setState(() {
      refreshing = true;
      loadingMore = false;
      error = null;
      paginationError = null;
    });
    try {
      final page = await widget.api.getRequestPage();
      if (!mounted || generation != pageGeneration) return;
      setState(() {
        requests = page.items.toList();
        nextPage = page.next;
      });
    } on Exception catch (exception) {
      if (mounted && generation == pageGeneration) {
        setState(() => error = exception.toString());
      }
    } finally {
      if (mounted && generation == pageGeneration) {
        setState(() {
          loading = false;
          refreshing = false;
        });
      }
    }
  }

  void onScroll() {
    if (scroll.position.extentAfter < 280 && paginationError == null) {
      unawaited(loadMore());
    }
  }

  Future<void> loadMore() async {
    final next = nextPage;
    if (next == null || loadingMore || refreshing) return;
    final generation = pageGeneration;
    setState(() {
      loadingMore = true;
      paginationError = null;
    });
    try {
      final page = await widget.api.getRequestPage(next);
      if (!mounted || generation != pageGeneration) return;
      final byId = {
        for (final item in requests) item['id']: item,
        for (final item in page.items) item['id']: item,
      };
      setState(() {
        requests = byId.values.toList();
        nextPage = page.next;
      });
    } on Exception catch (exception) {
      if (mounted && generation == pageGeneration) {
        setState(() => paginationError = exception.toString());
      }
    } finally {
      if (mounted && generation == pageGeneration) {
        setState(() => loadingMore = false);
      }
    }
  }

  Future<void> newRequest() async {
    final accountId = profile?['id'];
    if (accountId is! int) return;
    draftStore ??= RequestDraftStore(accountId: accountId, apiBase: apiBase);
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
    if (!mounted || reference == null) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Request $reference submitted.')));
    await reload();
  }

  void updateRow(Map<String, dynamic> updated) {
    if (!mounted) return;
    final index = requests.indexWhere((item) => item['id'] == updated['id']);
    if (index < 0) return;
    setState(() => requests[index] = _requestSummary(updated));
  }

  @override
  Widget build(BuildContext context) {
    final isRequester = profile?['role'] == 'requester';
    final isTechnician = profile?['role'] == 'technician';
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: const Row(
          children: [
            Image(
              image: AssetImage('assets/campuscare-emblem.webp'),
              width: 32,
              height: 32,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
            ),
            SizedBox(width: 8),
            Flexible(
              child: Text('CampusCare', overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        actions: [
          if (isTechnician)
            IconButton(
              tooltip: 'Profile',
              icon: const Icon(Icons.account_circle_outlined),
              onPressed: openProfile,
            ),
          IconButton(
            onPressed: openNotifications,
            tooltip: 'Notifications',
            icon: const Icon(Icons.notifications_outlined),
          ),
          if (isRequester)
            PopupMenuButton<_RequesterMenuAction>(
              tooltip: 'Profile',
              icon: const Icon(Icons.account_circle_outlined),
              onSelected: (action) async {
                switch (action) {
                  case _RequesterMenuAction.account:
                    await openProfile();
                  case _RequesterMenuAction.logOut:
                    await signOut();
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: _RequesterMenuAction.account,
                  child: Text('Account'),
                ),
                PopupMenuItem(
                  value: _RequesterMenuAction.logOut,
                  child: Text('Log out'),
                ),
              ],
            )
          else ...[
            IconButton(
              onPressed: refreshing ? null : reload,
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh),
            ),
            IconButton(
              onPressed: signOut,
              tooltip: 'Sign out',
              icon: const Icon(Icons.logout),
            ),
          ],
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
                      child: ListView.builder(
                        controller: scroll,
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                          16,
                          16,
                          16,
                          isRequester ? 96 : 24,
                        ),
                        itemCount: requests.length + 2,
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            return queueHeader(isRequester, isTechnician);
                          }
                          if (index == requests.length + 1) {
                            return paginationFooter();
                          }
                          return requestRow(requests[index - 1], isTechnician);
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
      floatingActionButton: isRequester
          ? FloatingActionButton.extended(
              onPressed: newRequest,
              icon: const Icon(Icons.add),
              label: const Text('New request'),
            )
          : null,
    );
  }

  Widget queueHeader(bool isRequester, bool isTechnician) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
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
          title: requests.isEmpty
              ? 'Could not load requests'
              : 'Could not refresh requests',
          message: error!,
          isError: true,
          action: OutlinedButton(onPressed: reload, child: const Text('Retry')),
        ),
        const SizedBox(height: 12),
      ],
      if (profileError != null && error == null) ...[
        RequestNotice(
          title: 'Could not load your profile',
          message: profileError!,
          isError: true,
          action: OutlinedButton(
            onPressed: loadProfile,
            child: const Text('Retry profile'),
          ),
        ),
        const SizedBox(height: 12),
      ],
      if (requests.isEmpty && error == null && profileError == null)
        RequestNotice(
          title: isTechnician ? 'No assigned requests' : 'No requests yet',
          message: isTechnician
              ? 'Refresh to check for newly assigned work.'
              : isRequester
              ? 'Use New request to report a maintenance issue.'
              : 'Submitted requests will appear here.',
        ),
    ],
  );

  Widget paginationFooter() {
    if (loadingMore) {
      return const Center(
        child: CircularProgressIndicator(
          semanticsLabel: 'Loading more requests',
        ),
      );
    }
    if (paginationError case final String message) {
      return RequestNotice(
        title: 'Could not load more requests',
        message: message,
        isError: true,
        action: OutlinedButton(
          onPressed: loadMore,
          child: const Text('Retry next page'),
        ),
      );
    }
    if (nextPage != null) {
      return Center(
        child: OutlinedButton(
          onPressed: loadMore,
          child: const Text('Load more requests'),
        ),
      );
    }
    return const SizedBox.shrink();
  }

  Widget requestRow(Map<String, dynamic> item, bool isTechnician) {
    final priority = item['priority'] as String?;
    final priorityLabel = priority == null ? null : requestLabel(priority);
    return Padding(
      key: ValueKey(item['id']),
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 8,
          ),
          title: Text(
            item['title'] as String,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item['reference_number'] as String),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    RequestBadge(value: item['status'] as String),
                    if (isTechnician && priority != null)
                      RequestBadge(
                        value: priority,
                        label: '$priorityLabel priority',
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
                request: item,
                userRole: profile?['role'] as String? ?? '',
                fetchOnOpen: true,
                onUpdated: updateRow,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class RequestDetailPage extends StatefulWidget {
  const RequestDetailPage({
    super.key,
    required this.api,
    required this.request,
    required this.userRole,
    this.fetchOnOpen = false,
    this.onUpdated,
    this.imagePicker,
  });
  final CampusCareApi api;
  final Map<String, dynamic> request;
  final String userRole;
  final bool fetchOnOpen;
  final ValueChanged<Map<String, dynamic>>? onUpdated;
  final ImagePicker? imagePicker;

  @override
  State<RequestDetailPage> createState() => _RequestDetailPageState();
}

class _RequestDetailPageState extends State<RequestDetailPage> {
  late Map<String, dynamic> request = widget.request;
  bool loadingDetails = false;
  bool updatingStatus = false;
  String? loadError;
  String? actionError;
  String? pendingStatus;
  _WorkUpdate pendingUpdate = const _WorkUpdate('');
  bool photoUploaded = false;

  String get status => request['status'] as String;

  @override
  void initState() {
    super.initState();
    if (widget.fetchOnOpen) unawaited(loadLatest());
  }

  Future<void> loadLatest() async {
    if (loadingDetails || updatingStatus) return;
    setState(() {
      loadingDetails = true;
      loadError = null;
    });
    try {
      final updated = await widget.api.get(
        '/requests/${request['id']}/',
      ) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() => request = updated);
      widget.onUpdated?.call(updated);
    } on Exception catch (exception) {
      if (mounted) {
        setState(() {
          loadError = exception.toString();
          if (exception is ApiRequestError &&
              (exception.statusCode == 403 || exception.statusCode == 404)) {
            request = _requestSummary(request);
          }
        });
      }
    } finally {
      if (mounted) setState(() => loadingDetails = false);
    }
  }

  Future<void> changeStatus(String newStatus) async {
    final oldLabel = requestLabel(status);
    final newLabel = requestLabel(newStatus);
    final update = await showDialog<_WorkUpdate>(
      context: context,
      builder: (_) => _WorkUpdateDialog(
        imagePicker: widget.imagePicker,
        oldLabel: oldLabel,
        newLabel: newLabel,
        initial: pendingStatus == newStatus
            ? pendingUpdate
            : const _WorkUpdate(''),
        allowPhoto:
            newStatus == 'resolved' &&
            !(pendingStatus == newStatus && photoUploaded),
      ),
    );
    if (update == null || !mounted || updatingStatus) return;
    if (pendingStatus != newStatus ||
        update.photoKey != pendingUpdate.photoKey) {
      photoUploaded = false;
    }
    pendingStatus = newStatus;
    pendingUpdate = update;

    setState(() {
      updatingStatus = true;
      actionError = null;
    });
    try {
      if (update.photo case final XFile photo when !photoUploaded) {
        await widget.api.uploadRequestPhoto(
          request['id'] as int,
          path: photo.path,
          key: update.photoKey!,
          caption: 'After repair',
        );
        photoUploaded = true;
        if (!mounted) return;
      }
      final updated = await widget.api.post(
        '/requests/${request['id']}/transition/',
        {
          'status': newStatus,
          if (update.notes.isNotEmpty) 'notes': update.notes,
        },
      ) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        request = {...request, ...updated};
        pendingStatus = null;
        pendingUpdate = const _WorkUpdate('');
        photoUploaded = false;
      });
      widget.onUpdated?.call(updated);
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
    final description = request['description'] as String?;
    final history = (request['status_history'] as List<dynamic>?)?.reversed;
    final attachments = request['attachments'] as List<dynamic>?;
    final hasCurrentDetails =
        description != null && !loadingDetails && loadError == null;
    final canManageWork = widget.userRole == 'technician' && hasCurrentDetails;
    final canStartWork =
        canManageWork && (status == 'assigned' || status == 'on_hold');
    final canPutOnHold =
        canManageWork && (status == 'assigned' || status == 'in_progress');
    final canResolve = canManageWork && status == 'in_progress';

    return Scaffold(
      appBar: AppBar(
        title: Text(request['reference_number'] as String),
        actions: [
          IconButton(
            onPressed: loadingDetails || updatingStatus ? null : loadLatest,
            tooltip: 'Refresh request',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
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
              if (loadingDetails)
                const LinearProgressIndicator(
                  semanticsLabel: 'Loading request details',
                ),
              if (loadError case final String message)
                RequestNotice(
                  title: 'Could not load current request details',
                  message: message,
                  isError: true,
                  action: OutlinedButton(
                    onPressed: loadLatest,
                    child: const Text('Retry details'),
                  ),
                ),
              if (description != null)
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
                        if (request['building_name'] case final String building)
                          Text('Building: $building'),
                        if (request['facility_name'] case final String facility)
                          Text(
                            'Facility: $facility (${request['facility_code']})',
                          ),
                        Text(
                          description,
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                      ],
                    ),
                  ),
                ),
              if (attachments != null) ...[
                const SizedBox(height: 24),
                Text(
                  'Evidence',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (attachments.isEmpty) const Text('No evidence attached.'),
                for (final entry in attachments)
                  ListTile(
                    leading: Icon(
                      entry['attachment_type'] == 'photo'
                          ? Icons.photo_outlined
                          : Icons.description_outlined,
                    ),
                    title: Text(
                      (entry['caption'] as String).isEmpty
                          ? (entry['attachment_type'] == 'photo'
                                ? 'Evidence photo'
                                : 'Evidence document')
                          : entry['caption'] as String,
                    ),
                    trailing: entry['attachment_type'] == 'photo'
                        ? const Icon(Icons.chevron_right)
                        : null,
                    onTap: entry['attachment_type'] == 'photo'
                        ? () => showEvidence(entry['id'] as int)
                        : null,
                  ),
              ],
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
              if (history != null) ...[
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
                        if (history.isEmpty)
                          const Text('No status updates recorded.'),
                        for (final entry in history)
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

  void showEvidence(int attachmentId) {
    final image = widget.api.loadEvidencePhoto(
      request['id'] as int,
      attachmentId,
    );
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Evidence photo'),
        content: FutureBuilder(
          future: image,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Text(
                'Could not open the photo. Close and try again.',
              );
            }
            if (!snapshot.hasData) {
              return const LinearProgressIndicator(
                semanticsLabel: 'Loading evidence photo',
              );
            }
            return Image.memory(
              snapshot.data!,
              fit: BoxFit.contain,
              semanticLabel: 'Request evidence',
              errorBuilder: (_, _, _) =>
                  const Text('Photo preview unavailable.'),
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _WorkUpdate {
  const _WorkUpdate(this.notes, {this.photo, this.photoKey});

  final String notes;
  final XFile? photo;
  final String? photoKey;
}

class _WorkUpdateDialog extends StatefulWidget {
  const _WorkUpdateDialog({
    this.imagePicker,
    required this.oldLabel,
    required this.newLabel,
    required this.initial,
    required this.allowPhoto,
  });

  final String oldLabel;
  final String newLabel;
  final _WorkUpdate initial;
  final bool allowPhoto;
  final ImagePicker? imagePicker;

  @override
  State<_WorkUpdateDialog> createState() => _WorkUpdateDialogState();
}

class _WorkUpdateDialogState extends State<_WorkUpdateDialog> {
  late String notes = widget.initial.notes;
  late XFile? photo = widget.initial.photo;
  late String? photoKey = widget.initial.photoKey;
  bool picking = false;
  String? error;

  Future<void> pick(ImageSource source) async {
    setState(() {
      picking = true;
      error = null;
    });
    try {
      final selected = await (widget.imagePicker ?? ImagePicker()).pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
        requestFullMetadata: false,
      );
      if (selected == null || !mounted) return;
      if (await selected.length() > 5 * 1024 * 1024 ||
          !RegExp(
            r'\.(jpe?g|png)$',
            caseSensitive: false,
          ).hasMatch(selected.path)) {
        if (mounted) {
          setState(() => error = 'Choose a JPEG or PNG photo up to 5 MB.');
        }
        return;
      }
      if (mounted) {
        setState(() {
          photo = selected;
          photoKey = const Uuid().v4();
        });
      }
    } on Exception {
      if (mounted) {
        setState(() => error = 'Could not open the photo picker. Try again.');
      }
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text('${widget.newLabel} request?'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Change status from ${widget.oldLabel} to ${widget.newLabel}?'),
        TextFormField(
          initialValue: notes,
          onChanged: (value) => notes = value,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Status notes (optional)',
          ),
        ),
        if (widget.allowPhoto) ...[
          const SizedBox(height: 16),
          const Text('After photo (optional)'),
          if (photo case final XFile selected)
            Image.file(
              File(selected.path),
              height: 100,
              fit: BoxFit.contain,
              semanticLabel: 'Selected after photo',
              errorBuilder: (_, _, _) =>
                  const Text('Photo preview unavailable.'),
            ),
          Wrap(
            spacing: 8,
            children: [
              if (Platform.isAndroid || Platform.isIOS)
                OutlinedButton(
                  onPressed: picking ? null : () => pick(ImageSource.camera),
                  child: const Text('Take photo'),
                ),
              OutlinedButton(
                onPressed: picking ? null : () => pick(ImageSource.gallery),
                child: const Text('Choose photo'),
              ),
              if (photo != null)
                TextButton(
                  onPressed: picking
                      ? null
                      : () => setState(() {
                          photo = null;
                          photoKey = null;
                        }),
                  child: const Text('Remove photo'),
                ),
            ],
          ),
          if (picking)
            const LinearProgressIndicator(semanticsLabel: 'Preparing photo'),
          if (error case final String message) Text(message),
        ],
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: picking
            ? null
            : () => Navigator.pop(
                context,
                _WorkUpdate(notes.trim(), photo: photo, photoKey: photoKey),
              ),
        child: const Text('Confirm'),
      ),
    ],
  );
}
