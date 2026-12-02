import 'package:flutter/material.dart';

import '../design_system/design_tokens.dart';
import '../models/messaging.dart';
import '../services/auth_session.dart';
import '../services/messaging_repository.dart';

class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key, required this.viewerId, this.repository, this.initialConversation});
  final String viewerId;
  final MessagingRepository? repository;
  final ChatConversation? initialConversation;

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  late final _repository = widget.repository ?? MessagingRepository();
  final _search = TextEditingController();
  List<ChatConversation> _chats = [];
  ChatConversation? _selected;
  String? _cursor, _error;
  bool _loading = true, _more = false;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialConversation;
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool older = false}) async {
    if (older && (_loading || !_more)) return;
    setState(() { _loading = true; _error = null; });
    try {
      final page = await _repository.inbox(before: older ? _cursor : null);
      if (!mounted) return;
      setState(() {
        final combined = {if (older) for (final c in _chats) c.id: c,
          for (final c in page.items) c.id: c};
        _chats = combined.values.toList();
        _cursor = page.nextCursor;
        _more = page.hasMore;
      });
    } catch (error) {
      if (mounted) setState(() => _error = _messageError(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _inbox() {
    final theme = Theme.of(context);
    final query = _search.text.trim().toLowerCase();
    final chats = _chats.where((chat) => chat.otherParticipant(widget.viewerId)
      .name.toLowerCase().contains(query)).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.all(16), child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text('Messages', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700))),
            IconButton(tooltip: 'Refresh conversations', onPressed: _loading ? null : () => _load(),
              icon: const Icon(Icons.refresh)),
          ]),
          const SizedBox(height: 4),
          Text('Connect with your engineering community.', style: theme.textTheme.bodySmall),
          const SizedBox(height: 16),
          TextField(controller: _search, onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(hintText: 'Search loaded chats', prefixIcon: Icon(Icons.search), isDense: true)),
        ],
      )),
      if (_loading) const LinearProgressIndicator(minHeight: 2),
      if (_error != null) Padding(padding: const EdgeInsets.all(12), child: Text(_error!, style: TextStyle(color: theme.colorScheme.error))),
      Expanded(child: chats.isEmpty
        ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Text(
            _loading ? 'Loading conversations…' : query.isNotEmpty ? 'No matching chats.' : 'No messages yet. Open a member profile to start a conversation.',
            textAlign: TextAlign.center)))
        : ListView.builder(primary: false, padding: const EdgeInsets.symmetric(horizontal: 8),
          itemCount: chats.length, itemBuilder: (context, index) {
            final chat = chats[index];
            final other = chat.otherParticipant(widget.viewerId);
            final last = chat.lastMessage;
            final preview = last?.type == ChatMessageType.listing
                ? last?.listing?.title ?? 'Listing unavailable' : last?.body ?? '';
            return Padding(padding: const EdgeInsets.only(bottom: 4), child: ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EngiRadius.md)),
              selected: _selected?.id == chat.id,
              selectedTileColor: theme.colorScheme.secondary.withValues(alpha: .12),
              leading: _ChatAvatar(name: other.name),
              title: Text(other.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: chat.unreadCount > 0 ? FontWeight.w700 : FontWeight.w500)),
              subtitle: Text(preview, maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: chat.unreadCount > 0 ? Badge(label: Text('${chat.unreadCount}')) : null,
              onTap: () => setState(() => _selected = chat),
            ));
          })),
      if (_more) TextButton(onPressed: _loading ? null : () => _load(older: true), child: const Text('Load more conversations')),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(padding: const EdgeInsets.all(12), child: Card(
      child: LayoutBuilder(builder: (context, area) {
        final wide = area.maxWidth >= 690;
        final selected = _selected;
        final chat = selected == null
          ? const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.forum_outlined, size: 52), SizedBox(height: 12),
              Text('Choose a conversation'),
            ]))
          : ConversationPane(key: ValueKey(selected.id), conversation: selected,
              viewerId: widget.viewerId, repository: _repository,
              onChanged: () { if (!_loading) _load(); },
              onBack: wide ? null : () => setState(() => _selected = null));
        if (!wide) return selected == null ? _inbox() : chat;
        return Row(children: [
          SizedBox(width: 300, child: _inbox()),
          VerticalDivider(width: 1, color: theme.colorScheme.outlineVariant),
          Expanded(child: chat),
        ]);
      }),
    ));
  }
}

String _messageError(Object error) =>
    error is AuthApiException ? error.message : 'Could not load messages. Please retry.';

class _ChatAvatar extends StatelessWidget {
  const _ChatAvatar({required this.name});
  final String name;
  @override
  Widget build(BuildContext context) => CircleAvatar(
    backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
    foregroundColor: Theme.of(context).colorScheme.onSecondaryContainer,
    child: Text(name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase()),
  );
}

class ConversationPane extends StatefulWidget {
  const ConversationPane({super.key, required this.conversation, required this.viewerId,
    required this.repository, this.onBack, this.onChanged});
  final ChatConversation conversation;
  final String viewerId;
  final MessagingRepository repository;
  final VoidCallback? onBack, onChanged;
  @override
  State<ConversationPane> createState() => _ConversationPaneState();
}

class _ConversationPaneState extends State<ConversationPane> {
  final _draft = TextEditingController();
  final _scroll = ScrollController();
  List<ChatMessage> _messages = [];
  String? _cursor, _error, _pendingId;
  bool _loading = true, _sending = false, _more = false, _reading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _draft.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool older = false}) async {
    if (older && (_loading || !_more)) return;
    setState(() { _loading = true; _error = null; });
    try {
      final page = await widget.repository.history(widget.conversation.id, before: older ? _cursor : null);
      if (!mounted) return;
      setState(() {
        final combined = {if (older) for (final m in _messages) m.id: m,
          for (final m in page.items) m.id: m};
        _messages = combined.values.toList();
        _cursor = page.nextCursor;
        _more = page.hasMore;
      });
    } catch (error) {
      if (mounted) setState(() => _error = _messageError(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    final text = _draft.text.trim();
    if (_sending || _loading || text.isEmpty || text.runes.length > 2000) return;
    final key = _pendingId ?? newClientMessageId();
    setState(() { _pendingId = key; _sending = true; _error = null; });
    try {
      final sent = await widget.repository.sendText(widget.conversation.id, clientMessageId: key, body: text);
      if (!mounted) return;
      setState(() {
        _messages = [sent, ..._messages.where((m) => m.id != sent.id)];
        _pendingId = null;
        _draft.clear();
      });
      if (_scroll.hasClients) _scroll.jumpTo(0);
      widget.onChanged?.call();
    } catch (error) {
      if (mounted) setState(() => _error = _messageError(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _markLoadedRead() async {
    if (_reading || _loading || _sending) return;
    final ids = _messages.where((m) => !m.isMine(widget.viewerId) && m.readAt == null).map((m) => m.id).toList();
    if (ids.isEmpty) return;
    setState(() { _reading = true; _error = null; });
    try {
      for (var i = 0; i < ids.length; i += 100) {
        await widget.repository.markRead(widget.conversation.id, ids.skip(i).take(100).toList());
        if (!mounted) return;
      }
      await _load();
      if (mounted) widget.onChanged?.call();
    } catch (error) {
      if (mounted) setState(() => _error = _messageError(error));
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final other = widget.conversation.otherParticipant(widget.viewerId);
    final hasUnread = _messages.any((m) => !m.isMine(widget.viewerId) && m.readAt == null);
    return Column(children: [
      Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8), child: Row(children: [
        if (widget.onBack != null) IconButton(tooltip: 'Back to messages', onPressed: widget.onBack, icon: const Icon(Icons.arrow_back)),
        _ChatAvatar(name: other.name),
        const SizedBox(width: 10),
        Expanded(child: Text(other.name, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
        IconButton(tooltip: 'Mark loaded messages read',
          onPressed: hasUnread && !_reading && !_loading && !_sending ? _markLoadedRead : null,
          icon: const Icon(Icons.done_all)),
        IconButton(tooltip: 'Refresh messages', onPressed: _loading || _sending || _reading ? null : () => _load(),
          icon: const Icon(Icons.refresh)),
      ])),
      const Divider(height: 1),
      if (_loading || _reading) const LinearProgressIndicator(minHeight: 2),
      if (_error != null) Padding(padding: const EdgeInsets.all(8), child: Text(_error!, style: TextStyle(color: theme.colorScheme.error))),
      Expanded(child: ColoredBox(color: theme.scaffoldBackgroundColor.withValues(alpha: .45),
        child: _messages.isEmpty && !_loading
          ? const Center(child: Text('Start the conversation.'))
          : ListView.builder(controller: _scroll, reverse: true, primary: false,
            padding: const EdgeInsets.all(12), itemCount: _messages.length + (_more ? 1 : 0),
            itemBuilder: (context, index) => index == _messages.length
              ? Center(child: TextButton(onPressed: _loading || _sending || _reading ? null : () => _load(older: true), child: const Text('Load older messages')))
              : _MessageBubble(message: _messages[index], mine: _messages[index].isMine(widget.viewerId))))),
      const Divider(height: 1),
      if (_pendingId != null && !_sending)
        Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Row(children: [
          const Expanded(child: Text('Send not confirmed. Retry with the same message ID.')),
          TextButton(onPressed: () => setState(() { _pendingId = null; _draft.clear(); }), child: const Text('Discard draft')),
        ])),
      Padding(padding: const EdgeInsets.all(10), child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(child: TextField(key: const ValueKey('chat-draft'), controller: _draft,
          readOnly: _pendingId != null, minLines: 1, maxLines: 4, maxLength: 2000,
          decoration: const InputDecoration(hintText: 'Write a message…', counterText: '', isDense: true),
          onChanged: (_) => setState(() {}))),
        const SizedBox(width: 8),
        IconButton.filled(tooltip: _pendingId == null ? 'Send message' : 'Retry message',
          onPressed: _sending || _loading || _reading || _draft.text.trim().isEmpty ? null : _send,
          icon: _sending ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send_outlined)),
      ])),
    ]);
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message, required this.mine});
  final ChatMessage message;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = mine ? theme.colorScheme.secondary : theme.colorScheme.surface;
    final ink = mine ? theme.colorScheme.onSecondary : theme.colorScheme.onSurface;
    final time = TimeOfDay.fromDateTime(message.createdAt.toLocal()).format(context);
    return Align(alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width < 600 ? 240 : 340),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(EngiRadius.lg)),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (message.type == ChatMessageType.listing) ...[
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.memory, color: ink),
              const SizedBox(width: 8),
              Flexible(child: Text(message.listing == null ? 'Listing unavailable' :
                '${message.listing!.title} · ₪${message.listing!.priceIls}', style: TextStyle(color: ink, fontWeight: FontWeight.w700))),
            ]),
            if (message.body.isNotEmpty) const SizedBox(height: 8),
          ],
          if (message.body.isNotEmpty) Text(message.body, style: TextStyle(color: ink)),
          const SizedBox(height: 5),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Text(time, style: theme.textTheme.labelSmall?.copyWith(color: ink.withValues(alpha: .85))),
            if (mine) ...[const SizedBox(width: 5), Icon(message.readAt == null ? Icons.check : Icons.done_all,
              color: ink, size: 15, semanticLabel: message.readAt == null ? 'Sent' : 'Read')],
          ]),
        ]),
      ));
  }
}
