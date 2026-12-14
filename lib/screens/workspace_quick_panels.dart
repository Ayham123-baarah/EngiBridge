import 'package:flutter/material.dart';
import '../l10n/engi_localization.dart';

import '../design_system/design_tokens.dart';
import '../design_system/widgets/profile_identity_header.dart';
import '../models/messaging.dart';
import '../services/messaging_repository.dart';
import '../services/community_repository.dart';
import 'messaging_activity_screen.dart';
import '../utils/group_message_notifications.dart';

enum QuickPanelAction { openAll, compose, invitations }

/// A dismissible utility panel; opening it does not navigate the workspace.
Future<T?> showWorkspacePanel<T>(BuildContext context, Widget child, {Rect? anchor}) {
  return showDialog<T>(
    context: context,
    barrierColor: Colors.transparent,
    builder: (context) => LayoutBuilder(builder: (context, area) {
      final desktop = area.maxWidth >= 600;
      final right = desktop && anchor != null
        ? (area.maxWidth - anchor.right).clamp(12.0, area.maxWidth - 410).toDouble() : 20.0;
      final top = desktop && anchor != null
        ? (anchor.bottom + 12).clamp(12.0, 110.0).toDouble() : desktop ? 76.0 : 12.0;
      return Dialog(
        alignment: desktop ? Alignment.topRight : Alignment.center,
        insetPadding: EdgeInsets.fromLTRB(12, top, right, 12),
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 18,
        shadowColor: Theme.of(context).colorScheme.shadow.withValues(alpha: .24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(width: 390,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: (area.maxHeight - top - 24).clamp(180.0, 510.0).toDouble()),
            child: LayoutBuilder(builder: (context, contentArea) =>
              contentArea.maxHeight < 360
                ? SingleChildScrollView(child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 460), child: child))
                : child))),
      );
    }),
  );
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
  bool _unreadOnly = false;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.fromLTRB(18, 10, 8, 6), child: Row(children: [
        Expanded(child: Text('Messages', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
        IconButton(tooltip: 'New message', onPressed: () => Navigator.pop(context, QuickPanelAction.compose),
          icon: const Icon(Icons.edit_square)),
        IconButton(tooltip: 'Refresh recent conversations', onPressed: () => setState(() {
          _future = widget.repository.inbox(limit: 30);
        }), icon: const Icon(Icons.refresh, size: 20)),
        IconButton(tooltip: 'Close messages', onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close, size: 20)),
      ])),
      Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        child: TextField(onChanged: (value) => setState(() => _query = value.trim().toLowerCase()),
          decoration: InputDecoration(isDense: true, prefixIcon: const Icon(Icons.search, size: 20),
            hintText: 'Search conversations',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24),
              borderSide: BorderSide(color: theme.colorScheme.outlineVariant))))),
      Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 8), child: Wrap(spacing: 8, children: [
        ChoiceChip(label: const Text('All'), selected: !_unreadOnly,
          onSelected: (_) => setState(() => _unreadOnly = false)),
        ChoiceChip(label: const Text('Unread'), selected: _unreadOnly,
          onSelected: (_) => setState(() => _unreadOnly = true)),
      ])),
      const Divider(height: 1),
      Flexible(child: FutureBuilder<ChatPage<ChatConversation>>(future: _future, builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const SizedBox(height: 88, child: Center(child: CircularProgressIndicator()));
        if (snapshot.hasError) {
          return Center(heightFactor: 1.8, child: TextButton(onPressed: () =>
            setState(() { _future = widget.repository.inbox(limit: 30); }), child: const Text('Unable to load. Retry')));
        }
        final chats = (snapshot.data?.items ?? []).where((chat) {
          final other = chat.otherParticipant(widget.viewerId);
          return (!_unreadOnly || chat.unreadCount > 0) &&
            (other.name.toLowerCase().contains(_query) || other.username.toLowerCase().contains(_query.replaceFirst(RegExp(r'^@'), '')));
        }).toList();
        if (chats.isEmpty) {
          return Center(heightFactor: 1, child: Padding(padding: const EdgeInsets.all(16), child: Column(
            mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.chat_bubble_outline, size: 36, color: theme.colorScheme.secondary),
              const SizedBox(height: 12),
              Text(_unreadOnly ? 'No unread conversations' : _query.isEmpty ? 'No conversations yet' : 'No matching conversations'),
              if (!_unreadOnly && _query.isEmpty) TextButton(onPressed: () => Navigator.pop(context, QuickPanelAction.compose), child: const Text('Start a conversation')),
            ])));
        }
        return ListView.builder(shrinkWrap: true, primary: false, padding: const EdgeInsets.symmetric(vertical: 6),
          itemCount: chats.length, itemBuilder: (context, i) {
            final chat = chats[i];
            final other = chat.otherParticipant(widget.viewerId);
            final last = chat.lastMessage;
            final preview = last == null ? 'Start a conversation' :
              last.type == ChatMessageType.listing ? 'Shared a listing' :
              sharedProjectMessageId(last.body) != null ? (context.isArabic ? 'مشروع هندسي مشارك' : 'Shared a project') :
              communityPostMessageId(last.body) != null ? (context.isArabic ? 'منشور مشارك' : 'Shared a post') : last.body;
            return ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              selected: chat.unreadCount > 0,
              selectedTileColor: EngiColors.accent.withValues(alpha: .08),
              leading: ProfileAvatar(name: other.name, url: other.avatarUrl, radius: 22),
              title: Text(other.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: chat.unreadCount > 0 ? FontWeight.w700 : FontWeight.w500)),
              subtitle: Text(last?.senderId == widget.viewerId ? 'You: $preview' : preview,
                maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(notificationAge(chat.updatedAt.toLocal(), DateTime.now()), style: theme.textTheme.labelSmall),
                if (chat.unreadCount > 0) Badge(label: Text('${chat.unreadCount}')),
              ]),
              onTap: () => Navigator.pop(context, chat),
            );
          });
      })),
      const Divider(height: 1),
      TextButton.icon(onPressed: () => Navigator.pop(context, QuickPanelAction.openAll),
        label: const Text('Open Messenger'), icon: const Icon(Icons.arrow_forward, size: 18),
        iconAlignment: IconAlignment.end),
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
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.fromLTRB(18, 10, 8, 6), child: Row(children: [
        Expanded(child: Text('Notifications', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
        IconButton(tooltip: 'Refresh notifications', onPressed: () => setState(() { _future = widget.repository.notifications(); }), icon: const Icon(Icons.refresh)),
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
      Flexible(child: FutureBuilder<List<Map<String, dynamic>>>(future: _future, builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const SizedBox(height: 88, child: Center(child: CircularProgressIndicator()));
        if (snapshot.hasError) return Center(heightFactor: 1.8, child: TextButton(onPressed: () => setState(() { _future = widget.repository.notifications(); }), child: const Text('Unable to load. Retry')));
        final groups = groupMessageNotifications(snapshot.data ?? []).where((row) =>
          !_unreadOnly || (row['unreadCount'] as int) > 0).toList();
        if (groups.isEmpty) {
          return Center(heightFactor: 1.4, child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.notifications_none, size: 38, color: theme.colorScheme.secondary),
            const SizedBox(height: 12), const Text('You are all caught up'),
          ]));
        }
        return ListView.builder(shrinkWrap: true, primary: false, padding: const EdgeInsets.symmetric(vertical: 6), itemCount: groups.length, itemBuilder: (context, i) {
          final row = groups[i];
          final sender = ChatParticipant.fromJson(Map<String, dynamic>.from(row['sender'] as Map));
          final count = row['unreadCount'] as int;
          final total = row['messageCount'] as int;
          final date = DateTime.tryParse('${row['createdAt']}')?.toLocal();
          return ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
      TextButton.icon(onPressed: () => Navigator.pop(context, QuickPanelAction.openAll),
        label: const Text('View all notifications'), icon: const Icon(Icons.arrow_forward, size: 18),
        iconAlignment: IconAlignment.end),
      const SizedBox(height: 6),
    ]);
  }
}
