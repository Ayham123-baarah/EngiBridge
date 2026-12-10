import 'package:flutter/material.dart';

import '../design_system/design_tokens.dart';
import '../design_system/widgets/profile_identity_header.dart';
import '../models/messaging.dart';
import '../services/messaging_repository.dart';
import 'messaging_activity_screen.dart';

enum QuickPanelAction { openAll, compose, invitations }

/// A dismissible utility panel; opening it does not navigate the workspace.
Future<T?> showWorkspacePanel<T>(BuildContext context, Widget child) {
  return showDialog<T>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: .12),
    builder: (context) => LayoutBuilder(builder: (context, area) {
      final desktop = area.maxWidth >= 600;
      return Dialog(
        alignment: desktop ? Alignment.topRight : Alignment.center,
        insetPadding: EdgeInsets.fromLTRB(12, desktop ? 76 : 12, 20, 12),
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 12,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(width: 390,
          height: (area.maxHeight - (desktop ? 100 : 36)).clamp(180.0, 510.0).toDouble(),
          child: child),
      );
    }),
  );
}

/// Group message notifications by conversation; retain the latest event and counts.
List<Map<String, dynamic>> groupMessageNotifications(List<Map<String, dynamic>> rows) {
  final sorted = [...rows]..sort((a, b) =>
    ('${b['createdAt']}').compareTo('${a['createdAt']}'));
  final groups = <String, Map<String, dynamic>>{};
  for (final row in sorted) {
    final id = row['conversationId'];
    if (id is! String) continue;
    final group = groups.putIfAbsent(id, () => {...row, 'messageCount': 0, 'unreadCount': 0});
    group['messageCount'] = (group['messageCount'] as int) + 1;
    if (row['readAt'] == null) {
      group['unreadCount'] = (group['unreadCount'] as int) + 1;
      group['readAt'] = null;
    }
  }
  return groups.values.toList();
}

class WorkspaceMessagesPanel extends StatefulWidget {
  const WorkspaceMessagesPanel({super.key, required this.repository, required this.viewerId});
  final MessagingRepository repository;
  final String viewerId;
  @override
  State<WorkspaceMessagesPanel> createState() => _WorkspaceMessagesPanelState();
}

class _WorkspaceMessagesPanelState extends State<WorkspaceMessagesPanel> {
  late Future<ChatPage<ChatConversation>> _future = widget.repository.inbox(limit: 30);
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.fromLTRB(18, 10, 8, 6), child: Row(children: [
        Expanded(child: Text('Messages', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
        IconButton(tooltip: 'New message', onPressed: () => Navigator.pop(context, QuickPanelAction.compose),
          icon: const Icon(Icons.edit_square)),
        IconButton(tooltip: 'Open messenger', onPressed: () => Navigator.pop(context, QuickPanelAction.openAll),
          icon: const Icon(Icons.open_in_full, size: 20)),
      ])),
      Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        child: TextField(onChanged: (value) => setState(() => _query = value.trim().toLowerCase()),
          decoration: const InputDecoration(isDense: true, prefixIcon: Icon(Icons.search),
            hintText: 'Search recent conversations'))),
      const Divider(height: 1),
      Expanded(child: FutureBuilder<ChatPage<ChatConversation>>(future: _future, builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Center(child: TextButton(onPressed: () =>
          setState(() => _future = widget.repository.inbox(limit: 30)), child: const Text('Unable to load. Retry')));
        final chats = (snapshot.data?.items ?? []).where((chat) =>
          chat.otherParticipant(widget.viewerId).name.toLowerCase().contains(_query)).toList();
        if (chats.isEmpty) return const Center(child: Text('No matching conversations'));
        return ListView.builder(padding: const EdgeInsets.symmetric(vertical: 6),
          itemCount: chats.length, itemBuilder: (context, i) {
            final chat = chats[i];
            final other = chat.otherParticipant(widget.viewerId);
            final last = chat.lastMessage;
            final preview = last == null ? 'Start a conversation' :
              last.type == ChatMessageType.listing ? 'Shared a listing' : last.body;
            return ListTile(
              selected: chat.unreadCount > 0,
              selectedTileColor: EngiColors.accent.withValues(alpha: .08),
              leading: ProfileAvatar(name: other.name, url: other.avatarUrl, radius: 22),
              title: Text(other.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: chat.unreadCount > 0 ? FontWeight.w700 : FontWeight.w500)),
              subtitle: Text(preview, maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(notificationAge(chat.updatedAt.toLocal(), DateTime.now()), style: theme.textTheme.labelSmall),
                if (chat.unreadCount > 0) Badge(label: Text('${chat.unreadCount}')),
              ]),
              onTap: () => Navigator.pop(context, chat),
            );
          });
      })),
      const Divider(height: 1),
      TextButton(onPressed: () => Navigator.pop(context, QuickPanelAction.openAll),
        child: const Text('Open Messenger')),
      const SizedBox(height: 6),
    ]);
  }
}

class WorkspaceNotificationsPanel extends StatefulWidget {
  const WorkspaceNotificationsPanel({super.key, required this.repository, required this.pendingInvitations});
  final MessagingRepository repository;
  final int pendingInvitations;
  @override
  State<WorkspaceNotificationsPanel> createState() => _WorkspaceNotificationsPanelState();
}

class _WorkspaceNotificationsPanelState extends State<WorkspaceNotificationsPanel> {
  late Future<List<Map<String, dynamic>>> _future = widget.repository.notifications();
  bool _unreadOnly = false;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.fromLTRB(18, 10, 8, 6), child: Row(children: [
        Expanded(child: Text('Notifications', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
        IconButton(tooltip: 'Refresh notifications', onPressed: () => setState(() =>
          _future = widget.repository.notifications()), icon: const Icon(Icons.refresh)),
        IconButton(tooltip: 'Close', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
      ])),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Wrap(spacing: 8, children: [
        ChoiceChip(label: const Text('All'), selected: !_unreadOnly, onSelected: (_) => setState(() => _unreadOnly = false)),
        ChoiceChip(label: const Text('Unread'), selected: _unreadOnly, onSelected: (_) => setState(() => _unreadOnly = true)),
      ])),
      if (!_unreadOnly || widget.pendingInvitations > 0)
        ListTile(
          leading: const CircleAvatar(child: Icon(Icons.group_add_outlined)),
          title: const Text('Project invitations'),
          subtitle: Text(widget.pendingInvitations > 0 ? '${widget.pendingInvitations} pending' : 'View your invitations'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.pop(context, QuickPanelAction.invitations),
        ),
      const Divider(height: 1),
      Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(future: _future, builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Center(child: TextButton(onPressed: () => setState(() =>
          _future = widget.repository.notifications()), child: const Text('Unable to load. Retry')));
        final groups = groupMessageNotifications(snapshot.data ?? []).where((row) =>
          !_unreadOnly || (row['unreadCount'] as int) > 0).toList();
        if (groups.isEmpty) return const Center(child: Text('You are all caught up'));
        return ListView.builder(itemCount: groups.length, itemBuilder: (context, i) {
          final row = groups[i];
          final sender = ChatParticipant.fromJson(Map<String, dynamic>.from(row['sender'] as Map));
          final count = row['unreadCount'] as int;
          final total = row['messageCount'] as int;
          final date = DateTime.tryParse('${row['createdAt']}')?.toLocal();
          return ListTile(
            selected: count > 0, selectedTileColor: EngiColors.accent.withValues(alpha: .08),
            leading: ProfileAvatar(name: sender.name, url: sender.avatarUrl, radius: 22),
            title: Text(sender.name, style: TextStyle(fontWeight: count > 0 ? FontWeight.w700 : FontWeight.w500)),
            subtitle: Text('${count > 0 ? '$count unread' : '$total recent'} message${(count > 0 ? count : total) == 1 ? '' : 's'}'
              '${date == null ? '' : ' · ${notificationAge(date, DateTime.now())}'}'),
            trailing: count > 0 ? Icon(Icons.circle, size: 9, color: theme.colorScheme.secondary) : const Icon(Icons.chevron_right),
            onTap: () => Navigator.pop(context, row['conversationId']),
          );
        });
      })),
      const Divider(height: 1),
      TextButton(onPressed: () => Navigator.pop(context, QuickPanelAction.openAll),
        child: const Text('View all notifications')),
      const SizedBox(height: 6),
    ]);
  }
}
