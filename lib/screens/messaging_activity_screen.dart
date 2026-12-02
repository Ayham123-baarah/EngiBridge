import 'dart:async';

import 'package:flutter/material.dart';
import '../services/auth_session.dart';
import '../services/messaging_repository.dart';
import '../services/messaging_realtime.dart';
import '../models/messaging.dart';
import '../design_system/widgets/profile_identity_header.dart';

/// Notification center displays incoming unread messages, without copying bodies.
class MessagingActivityScreen extends StatefulWidget {
  const MessagingActivityScreen({super.key, required this.repository, this.realtime, this.moderation = false});
  final MessagingRepository repository;
  final MessagingRealtime? realtime;
  final bool moderation;
  @override
  State<MessagingActivityScreen> createState() => _MessagingActivityScreenState();
}

class _MessagingActivityScreenState extends State<MessagingActivityScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true, _requesting = false;
  String? _error;
  StreamSubscription<Map<String, dynamic>>? _events;
  Timer? _timer;
  final _owner = authSession.user;

  @override
  void initState() {
    super.initState();
    _load();
    if (!widget.moderation) {
      _events = widget.realtime?.events.listen((event) {
        if (event['type'] == 'changed' || event['type'] == 'ready') unawaited(_load(silent: true));
      });
      _timer = Timer.periodic(const Duration(seconds: 4), (_) {
        if (mounted && WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
            (ModalRoute.isCurrentOf(context) ?? false)) {
          unawaited(_load(silent: true));
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_events?.cancel());
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (_requesting || !identical(authSession.user, _owner)) return;
    _requesting = true;
    if (!silent) setState(() { _loading = true; _error = null; });
    try {
      final items = widget.moderation ? await widget.repository.reports() : await widget.repository.notifications();
      if (mounted && identical(authSession.user, _owner)) setState(() { _items = items; _error = null; });
    } catch (_) {
      if (mounted && !silent) setState(() => _error = 'Unable to load. Please retry.');
    } finally {
      _requesting = false;
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resolve(String id) async {
    final confirm = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Resolve report?'),
      content: const Text('Confirm only after reviewing the reported issue. This does not automatically suspend the member.'),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Resolve'))],
    ));
    if (confirm != true || !mounted || !identical(authSession.user, _owner)) return;
    try { await widget.repository.resolveReport(id); if (mounted) await _load(); }
    catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Unable to resolve report.'))); }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: authSession, builder: (_, _) {
    final active = identical(authSession.user, _owner) && authSession.isAuthenticated;
    return Scaffold(
      appBar: AppBar(title: Text(widget.moderation ? 'Chat reports' : 'Notifications'),
        actions: [IconButton(tooltip: 'Refresh', onPressed: active && !_loading ? _load : null, icon: const Icon(Icons.refresh))]),
      body: !active ? const Center(child: Text('Session ended.')) : Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760), child: Column(children: [
          if (_loading) const LinearProgressIndicator(),
          if (_error != null) Padding(padding: const EdgeInsets.all(12), child: Text(_error!)),
          Expanded(child: _items.isEmpty
            ? Center(child: Text(_loading ? 'Loading…' : widget.moderation ? 'No open reports' : 'No unread message notifications'))
            : ListView.builder(padding: const EdgeInsets.all(16), itemCount: _items.length, itemBuilder: (context, index) {
              final item = _items[index];
              if (widget.moderation) {
                return Card(child: ListTile(
                  title: Text('${item['reason']} · ${item['reportedName'] ?? item['reportedId']}'),
                  subtitle: Text('Reporter: ${item['reporterName'] ?? item['reporterId']}\n${item['detail']}\n${item['createdAt']}'),
                  trailing: TextButton(onPressed: () => _resolve(item['id'] as String), child: const Text('Resolve')),
                ));
              }
              final sender = ChatParticipant.fromJson(Map<String, dynamic>.from(item['sender'] as Map));
              final date = DateTime.tryParse('${item['createdAt']}')?.toLocal();
              return Card(child: ListTile(
                leading: ProfileAvatar(name: sender.name, url: sender.avatarUrl, radius: 22),
                title: Text(sender.name), subtitle: Text(date == null ? 'New message' :
                  'New message · ${MaterialLocalizations.of(context).formatShortDate(date)} ${TimeOfDay.fromDateTime(date).format(context)}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.pop(context, item['conversationId'] as String),
              ));
            })),
        ]),
      )),
    );
  });
}
