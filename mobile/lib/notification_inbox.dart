import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'campus_theme.dart';
import 'campuscare_api.dart';

class NotificationInbox extends StatefulWidget {
  const NotificationInbox({
    super.key,
    required this.api,
    required this.openRequest,
  });

  final CampusCareApi api;
  final Future<void> Function(int) openRequest;

  @override
  State<NotificationInbox> createState() => _NotificationInboxState();
}

class _NotificationInboxState extends State<NotificationInbox> {
  final items = <int, Map<String, dynamic>>{};
  String? next;
  String? error;
  bool loading = false;
  bool retryNext = false;
  int? opening;

  @override
  void initState() {
    super.initState();
    unawaited(load());
  }

  Future<void> load({bool more = false}) async {
    if (loading || opening != null || (more && next == null)) return;
    setState(() {
      loading = true;
      error = null;
      retryNext = more;
    });
    try {
      final page = await widget.api.getNotificationPage(more ? next : null);
      if (!mounted) return;
      setState(() {
        if (!more) items.clear();
        for (final row in page.items) {
          items[row['id'] as int] = row;
        }
        next = page.next;
      });
    } on Exception catch (failure) {
      if (mounted) setState(() => error = failure.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> open(Map<String, dynamic> row) async {
    if (opening != null || loading) return;
    final id = row['id'] as int;
    setState(() => opening = id);
    try {
      if (row['is_read'] != true) {
        final updated = await widget.api.post(
          '/notifications/$id/mark-read/',
          {},
        ) as Map<String, dynamic>;
        if (!mounted) return;
        setState(() => items[id] = updated);
      }
      if (row['maintenance_request'] case final int requestId) {
        await widget.openRequest(requestId);
      }
    } on Exception catch (failure) {
      if (!mounted) return;
      final unavailable =
          failure is ApiRequestError &&
          (failure.statusCode == 403 || failure.statusCode == 404);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            unavailable
                ? 'This request is no longer available to your account.'
                : failure.toString(),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => opening = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = items.values.toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(
            onPressed: loading || opening != null ? null : load,
            tooltip: 'Refresh notifications',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: CampusContent(
        child: RefreshIndicator(
          onRefresh: load,
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            itemCount: rows.length + 2,
            itemBuilder: (context, index) {
              if (index == 0) {
                if (loading) {
                  return const LinearProgressIndicator(
                    semanticsLabel: 'Loading notifications',
                  );
                }
                if (error case final String message) {
                  return RequestNotice(
                    title: 'Could not load notifications',
                    message: message,
                    isError: true,
                    action: OutlinedButton(
                      onPressed: () => load(more: retryNext),
                      child: const Text('Retry'),
                    ),
                  );
                }
                return rows.isEmpty
                    ? const Text('No notifications yet.')
                    : const SizedBox.shrink();
              }
              if (index == rows.length + 1) {
                return next == null || error != null
                    ? const SizedBox.shrink()
                    : Center(
                        child: OutlinedButton(
                          onPressed: loading || opening != null
                              ? null
                              : () => load(more: true),
                          child: const Text('Load more notifications'),
                        ),
                      );
              }
              final row = rows[index - 1];
              final unread = row['is_read'] != true;
              final created = DateTime.tryParse(
                row['created_at']?.toString() ?? '',
              )?.toLocal();
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    key: ValueKey(row['id']),
                    enabled:
                        opening == null &&
                        !loading &&
                        (unread || row['maintenance_request'] != null),
                    onTap: () => open(row),
                    leading: Icon(
                      unread
                          ? Icons.mark_email_unread_outlined
                          : Icons.drafts_outlined,
                    ),
                    title: Text(row['title'] as String),
                    subtitle: Text(
                      [
                        if (unread) 'Unread',
                        row['message'] as String,
                        if (created != null)
                          MaterialLocalizations.of(context)
                              .formatMediumDate(created),
                      ].join('\n'),
                    ),
                    trailing: row['maintenance_request'] == null
                        ? null
                        : const Icon(Icons.chevron_right),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
