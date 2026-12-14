import '../l10n/engi_localization.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../services/auth_session.dart';
import '../services/hardware_projects_repository.dart';
import 'project_team_dialog.dart';
import 'community_activity_panel.dart';
import '../services/messaging_repository.dart';
import '../services/messaging_realtime.dart';
import '../services/messaging_visibility.dart';
import '../models/messaging.dart';
import '../utils/group_message_notifications.dart';
import '../design_system/widgets/profile_identity_header.dart';

String notificationAge(DateTime date, DateTime now, {bool arabic = false}) {
  final age = now.difference(date);
  if (arabic) {
    if (age.inMinutes < 1) return 'الآن';
    if (age.inMinutes < 60) return 'قبل ${age.inMinutes} دقيقة';
    if (age.inHours < 24) return 'قبل ${age.inHours} ساعة';
    return 'قبل ${age.inDays} يوم';
  }
  if (age.inMinutes < 1) return 'Just now';
  if (age.inMinutes < 60) return '${age.inMinutes} minute${age.inMinutes == 1 ? '' : 's'} ago';
  if (age.inHours < 24) return '${age.inHours} hour${age.inHours == 1 ? '' : 's'} ago';
  return '${age.inDays} day${age.inDays == 1 ? '' : 's'} ago';
}

/// Embedded workspace view. Read state is authoritative message readAt.
class MessagingActivityScreen extends StatefulWidget {
  const MessagingActivityScreen({super.key, required this.repository, this.realtime,
    this.moderation = false, this.onOpenConversation, this.unreadCount, this.onProjectInvitationsChanged, this.onClose, this.onReadChanged, this.communityUnread, this.onCommunityReadChanged});
  final MessagingRepository repository;
  final MessagingRealtime? realtime;
  final bool moderation;
  final ValueChanged<String>? onOpenConversation;
  final ValueListenable<int>? unreadCount, communityUnread;
  final VoidCallback? onCommunityReadChanged;
  final VoidCallback? onProjectInvitationsChanged, onClose, onReadChanged;
  @override
  State<MessagingActivityScreen> createState() => _MessagingActivityScreenState();
}

class _MessagingActivityScreenState extends State<MessagingActivityScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true, _requesting = false, _unreadOnly = false, _resolving = false;
  String? _error;
  bool _communityTab = false;
  int? _pendingInvitations;
  bool _checkingInvitations = false, _marking = false;
  StreamSubscription<Map<String, dynamic>>? _events;
  Timer? _timer;
  final _owner = authSession.user;

  @override
  void initState() {
    super.initState();
    _load();
    if (!widget.moderation) {
      unawaited(_loadInvitations());
      _events = widget.realtime?.events.listen((event) {
        if (mounted && messagingCanRefresh(WidgetsBinding.instance.lifecycleState) &&
            (event['type'] == 'changed' || event['type'] == 'ready')) {
          unawaited(_load(silent: true));
        }
      });
      _timer = Timer.periodic(const Duration(seconds: 4), (_) {
        if (mounted && messagingCanRefresh(WidgetsBinding.instance.lifecycleState) &&
            (ModalRoute.isCurrentOf(context) ?? false)) {
          unawaited(_load(silent: true));
          unawaited(_loadInvitations());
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
    if (_requesting || _marking || !identical(authSession.user, _owner)) return;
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

  Future<void> _loadInvitations() async {
    if (_checkingInvitations || widget.moderation || !identical(authSession.user, _owner)) return;
    _checkingInvitations = true;
    try {
      final rows = await const HardwareProjectsRepository().invitations();
      if (mounted && identical(authSession.user, _owner)) {
        setState(() => _pendingInvitations = rows.where((row) => row['status'] == 'PENDING').length);
      }
    } catch (_) {
      // Conversation notifications remain available if project invitations fail.
    } finally {
      _checkingInvitations = false;
    }
  }

  Future<void> _openProjectInvitations() async {
    final changed = await showProjectInvitationsDialog(context, const HardwareProjectsRepository());
    if (!mounted || !identical(authSession.user, _owner)) return;
    if (changed == true) widget.onProjectInvitationsChanged?.call();
    await _loadInvitations();
  }

  Future<void> _resolve(String id) async {
    if (_resolving) return;
    final confirm = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const EngiText('Resolve report?'),
      content: const EngiText('Confirm only after reviewing the reported issue. This does not automatically suspend the member.'),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const EngiText('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const EngiText('Resolve'))],
    ));
    if (confirm != true || !mounted || _resolving || !identical(authSession.user, _owner)) return;
    setState(() => _resolving = true);
    try {
      await widget.repository.resolveReport(id);
      if (mounted) await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: EngiText('Unable to resolve report.')));
      }
    } finally {
      if (mounted) setState(() => _resolving = false);
    }
  }

  Future<void> _markRecentRead() async {
    if (_marking || _requesting || !identical(authSession.user, _owner)) return;
    final byChat = <String, List<String>>{};
    for (final row in _items) {
      final chat = row['conversationId'];
      final id = row['id'];
      if (row['readAt'] == null && chat is String && id is String) {
        byChat.putIfAbsent(chat, () => []).add(id);
      }
    }
    if (byChat.isEmpty) return;
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const EngiText('Mark recent messages as read?'),
      content: const EngiText('This marks the currently loaded message notifications as read, including their read receipts. Project invitations are not changed.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const EngiText('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const EngiText('Mark as read')),
      ],
    ));
    if (!mounted || confirmed != true || _marking || !identical(authSession.user, _owner)) return;
    setState(() => _marking = true);
    try {
      for (final entry in byChat.entries) {
        if (!mounted || !identical(authSession.user, _owner)) return;
        await widget.repository.markRead(entry.key, entry.value);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: EngiText('Some messages could not be marked as read. Please retry.')));
      }
    } finally {
      if (mounted && identical(authSession.user, _owner)) {
        setState(() => _marking = false);
        widget.onReadChanged?.call();
        await _load();
      }
    }
  }

  Widget _countLabel(int count) => Text(context.isArabic ? '$count غير مقروءة' : '$count unread',
    style: TextStyle(color: Theme.of(context).colorScheme.secondary, fontWeight: FontWeight.w700));

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: authSession, builder: (_, _) {
    final active = identical(authSession.user, _owner) && authSession.isAuthenticated;
    final theme = Theme.of(context);
    final grouped = widget.moderation ? _items : groupMessageNotifications(_items);
    final items = _unreadOnly && !widget.moderation ? grouped.where((row) => row['readAt'] == null).toList() : grouped;
    if (!active) return const Center(child: EngiText('Session ended.'));
    if (_communityTab && !widget.moderation) {
      return CommunityActivityPanel(onBack: () => setState(() => _communityTab = false),
        onClose: widget.onClose, onReadChanged: widget.onCommunityReadChanged);
    }
    return Padding(padding: EdgeInsets.all(widget.moderation || widget.onClose != null ? 0 : 16),
      child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1000),
        child: Material(color: theme.colorScheme.surface, borderRadius: BorderRadius.circular(widget.onClose == null ? 16 : 0),
          clipBehavior: Clip.antiAlias, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(padding: EdgeInsets.all(widget.onClose != null ? 14 : 20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: EngiText(widget.moderation ? 'Open reports' : 'Notifications',
                  style: theme.textTheme.headlineSmall?.copyWith(fontFamily: 'EngiSerif', color: theme.colorScheme.primary, fontWeight: FontWeight.w700))),
                IconButton(tooltip: 'Refresh', onPressed: _loading ? null : () {
                  unawaited(_load());
                  if (!widget.moderation) unawaited(_loadInvitations());
                }, icon: const Icon(Icons.refresh)),
                if (widget.onClose != null) IconButton(tooltip: 'Close notifications', onPressed: widget.onClose, icon: const Icon(Icons.close)),
              ]),
              if (widget.onClose == null) EngiText(widget.moderation ? 'Review member reports without accessing private chats.' : 'Stay updated on engineering conversations and project invitations.'),
              if (!widget.moderation) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(onPressed: () => setState(() => _communityTab = true),
                  icon: const Icon(Icons.forum_outlined), label: widget.communityUnread == null
                    ? Text(context.isArabic ? 'نشاط المجتمع' : 'Community activity')
                    : ValueListenableBuilder<int>(valueListenable: widget.communityUnread!,builder: (context,count,_) =>
                      Text(context.isArabic ? 'نشاط المجتمع${count > 0 ? ' ($count)' : ''}' : 'Community activity${count > 0 ? ' ($count)' : ''}'))),
                if (widget.onClose == null) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(onPressed: _openProjectInvitations,
                  icon: const Icon(Icons.group_add_outlined), label: Text((_pendingInvitations ?? 0) > 0
                    ? 'Project invitations ($_pendingInvitations)' : 'Project invitations')),
                ],
                SizedBox(height: widget.onClose != null ? 6 : 16),
                Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  ChoiceChip(label: const EngiText('All'), selected: !_unreadOnly, onSelected: (_) => setState(() => _unreadOnly = false)),
                  ChoiceChip(label: const EngiText('Unread'), selected: _unreadOnly, onSelected: (_) => setState(() => _unreadOnly = true)),
                  if (widget.unreadCount != null)
                    ValueListenableBuilder<int>(valueListenable: widget.unreadCount!, builder: (_, count, _) => _countLabel(count)),
                ]),
                if (widget.onClose != null) Align(alignment: Alignment.centerRight, child: TextButton.icon(
                  onPressed: _marking || _loading || !_items.any((row) => row['readAt'] == null) ? null : _markRecentRead,
                  icon: const Icon(Icons.done_all, size: 18), label: EngiText(_marking ? 'Updating…' : 'Mark recent as read'))),
              ],
            ])),
            const Divider(height: 1),
            if (_loading) const LinearProgressIndicator(minHeight: 2),
            if (_error != null) Padding(padding: const EdgeInsets.all(12), child: Text(_error!)),
            if (widget.onClose != null && (!_unreadOnly || (_pendingInvitations ?? 0) > 0)) Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 4), child: Material(
                color: (_pendingInvitations ?? 0) > 0 ? theme.colorScheme.secondary.withValues(alpha: .09) : Colors.transparent,
                borderRadius: BorderRadius.circular(10), child: ListTile(
                  leading: CircleAvatar(backgroundColor: theme.colorScheme.secondary.withValues(alpha: .12),
                    foregroundColor: theme.colorScheme.secondary, child: const Icon(Icons.group_add_outlined)),
                  title: const EngiText('Project invitations'),
                  subtitle: Text((_pendingInvitations ?? 0) > 0 ? (context.isArabic ? '$_pendingInvitations قيد الانتظار' : '$_pendingInvitations pending') : context.tr('View your invitations')),
                  trailing: const Icon(Icons.chevron_right), onTap: _openProjectInvitations,
                ))),
            Expanded(child: items.isEmpty
              ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(widget.moderation ? Icons.flag_outlined : Icons.notifications_none, size: 46, color: theme.colorScheme.secondary),
                const SizedBox(height: 12),
                EngiText(_loading ? 'Loading…' : widget.moderation ? 'No open reports' : _unreadOnly ? 'You are all caught up' : 'No notifications yet'),
              ])))
              : ListView.separated(padding: const EdgeInsets.all(12), itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 5), itemBuilder: (context, index) {
                  final item = items[index];
                  if (widget.moderation) {
                    return Card(child: ListTile(
                      title: Text('${item['reason']} · ${item['reportedName'] ?? item['reportedId']}'),
                      subtitle: Text('Reporter: ${item['reporterName'] ?? item['reporterId']}\n${item['detail']}\n${item['createdAt']}'),
                      trailing: TextButton(onPressed: _resolving ? null : () => _resolve(item['id'] as String), child: const EngiText('Resolve')),
                    ));
                  }
                  final sender = ChatParticipant.fromJson(Map<String, dynamic>.from(item['sender'] as Map));
                  final date = DateTime.tryParse('${item['createdAt']}')?.toLocal();
                  final unread = item['readAt'] == null;
                  final count = (item['unreadCount'] as int?) ?? 0;
                  final total = (item['messageCount'] as int?) ?? 1;
                  final summary = context.isArabic
                    ? (count > 0 ? '$count رسالة غير مقروءة' : '$total رسالة حديثة')
                    : '${count > 0 ? '$count unread' : '$total recent'} message${(count > 0 ? count : total) == 1 ? '' : 's'}';
                  return Material(color: unread ? theme.colorScheme.secondary.withValues(alpha: .09) : theme.colorScheme.surface,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: unread ? theme.colorScheme.secondary.withValues(alpha: .35) : widget.onClose != null ? Colors.transparent : theme.colorScheme.outlineVariant)),
                    child: ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
                      leading: ProfileAvatar(name: sender.name, url: sender.avatarUrl, radius: 22),
                      title: Text(sender.name, style: TextStyle(fontWeight: unread ? FontWeight.w700 : FontWeight.w500)),
                      subtitle: Text('$summary'
                        '${date == null ? '' : ' · ${notificationAge(date, DateTime.now(), arabic: context.isArabic)}'}'),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (unread) Icon(Icons.circle, size: 9, color: theme.colorScheme.secondary),
                        const SizedBox(width: 8), const Icon(Icons.chevron_right),
                      ]),
                      onTap: widget.onOpenConversation == null ? null : () => widget.onOpenConversation!(item['conversationId'] as String),
                    ));
                })),
            if (!widget.moderation && widget.onClose == null)
              const Padding(padding: EdgeInsets.all(12), child: EngiText('Recent incoming messages, grouped by conversation.', textAlign: TextAlign.center)),
          ]),
        ),
      )),
    );
  });
}
