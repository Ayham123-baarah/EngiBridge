import 'community_screen.dart';
import 'hardware_projects_screen.dart';
import '../services/hardware_projects_repository.dart';
import '../models/hardware_project.dart';
import '../services/community_repository.dart';
import '../l10n/engi_localization.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../design_system/design_tokens.dart';
import '../design_system/widgets/profile_identity_header.dart';
import '../models/messaging.dart';
import '../services/auth_session.dart';
import '../services/messaging_repository.dart';
import 'recipient_search_dialog.dart';
import 'chat_actions.dart';
import 'components_screen.dart';
import '../services/messaging_realtime.dart';
import '../services/messaging_visibility.dart';

const _refreshInterval = Duration(seconds: 4);

bool _canRefresh(BuildContext context) {
  final lifecycle = WidgetsBinding.instance.lifecycleState;
  return messagingCanRefresh(lifecycle) &&
      (ModalRoute.isCurrentOf(context) ?? true) && TickerMode.valuesOf(context).enabled;
}

bool _canAcknowledge(BuildContext context) =>
    messagingCanAcknowledge(WidgetsBinding.instance.lifecycleState) && _canRefresh(context);

class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key, required this.viewerId, this.repository, this.initialConversation, this.onUnreadChanged, this.realtime, this.onOpenListing, this.onOpenProject, this.floating = false, this.active = true, this.conversationRequest = 0});
  final String viewerId;
  final MessagingRepository? repository;
  final ChatConversation? initialConversation;
  final VoidCallback? onUnreadChanged;
  final ValueChanged<String>? onOpenListing;
  final ValueChanged<HardwareProject>? onOpenProject;
  final MessagingRealtime? realtime;
  final bool floating, active;
  final int conversationRequest;

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  late final _repository = widget.repository ?? MessagingRepository();
  final _search = TextEditingController();
  List<ChatConversation> _chats = [];
  ChatConversation? _selected;
  String? _cursor, _error;
  bool _loading = true, _more = false, _opening = false;
  bool _requesting = false;
  Timer? _refreshTimer;
  StreamSubscription<Map<String, dynamic>>? _events;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialConversation;
    _load();
    _events = widget.realtime?.events.listen((event) {
      if (mounted && _canRefresh(context) && (event['type'] == 'changed' || event['type'] == 'ready')) {
        unawaited(_load(silent: true));
      }
    });
    _refreshTimer = Timer.periodic(_refreshInterval, (_) {
      if (mounted && !_opening && _canRefresh(context) && _chats.length <= 100) {
        unawaited(_load(silent: true));
      }
    });
  }

  @override
  void didUpdateWidget(covariant MessagesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialConversation != null && (oldWidget.initialConversation?.id != widget.initialConversation!.id || oldWidget.conversationRequest != widget.conversationRequest)) {
      _selected = widget.initialConversation;
    }
    if (!oldWidget.active && widget.active) unawaited(_load(silent: true));
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    unawaited(_events?.cancel());
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool older = false, bool silent = false}) async {
    if (_requesting || (older && !_more)) return;
    _requesting = true;
    if (!silent) setState(() { _loading = true; _error = null; });
    try {
      final limit = silent ? (_chats.length + 30).clamp(30, 100).toInt() : 30;
      final page = await _repository.inbox(limit: limit, before: older ? _cursor : null);
      if (!mounted) return;
      setState(() {
        final combined = {if (older) for (final c in _chats) c.id: c,
          for (final c in page.items) c.id: c};
        _chats = combined.values.toList();
        final selected = _selected;
        if (selected != null) _selected = combined[selected.id] ?? selected;
        _cursor = page.nextCursor;
        _more = page.hasMore;
      });
    } catch (error) {
      if (mounted && !silent) setState(() => _error = _messageError(error));
    } finally {
      _requesting = false;
      if (mounted && !silent) setState(() => _loading = false);
    }
  }

  Future<void> _newMessage() async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      final recipient = await showDialog<ChatParticipant>(
        context: context,
        builder: (_) => RecipientSearchDialog(repository: _repository),
      );
      if (!mounted || recipient == null) return;
      final chat = await _repository.open(recipient.id);
      if (!mounted) return;
      setState(() {
        _search.clear();
        _selected = chat;
      });
    } catch (error) {
      if (mounted) setState(() => _error = _messageError(error));
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  void _openSharedListing(String id) {
    final callback = widget.onOpenListing;
    if (callback != null) {
      callback(id);
      return;
    }
    final owner = authSession.user;
    if (owner == null || owner.id != widget.viewerId) return;
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => Scaffold(
      appBar: AppBar(title: const EngiText('Marketplace')),
      body: ListenableBuilder(listenable: authSession, builder: (_, _) =>
        identical(authSession.user, owner)
          ? ComponentsScreen(initialComponentId: 'listing:$id')
          : const Center(child: EngiText('Session ended.'))),
    )));
  }

  Widget _inbox() {
    final theme = Theme.of(context);
    final query = _search.text.trim().toLowerCase();
    final chats = _chats.where((chat) {
      final person = chat.otherParticipant(widget.viewerId);
      final handle = query.startsWith('@') ? query.substring(1) : query;
      return person.name.toLowerCase().contains(query) ||
        person.username.toLowerCase().contains(handle);
    }).toList();
    return ColoredBox(color: _inboxSurface(theme), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: EdgeInsets.all(widget.floating ? 12 : 20), child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: EngiText(widget.floating ? 'Conversations' : 'Messages', style: (widget.floating ? theme.textTheme.titleMedium : theme.textTheme.headlineSmall)?.copyWith(fontFamily: 'EngiSerif', fontWeight: FontWeight.w700, color: theme.colorScheme.primary))),
            if (widget.floating) IconButton(tooltip: 'New Message', onPressed: _opening ? null : _newMessage,
              icon: const Icon(Icons.edit_square, size: 20), color: theme.colorScheme.secondary,
              visualDensity: VisualDensity.compact),
            IconButton(tooltip: 'Refresh conversations', onPressed: _loading ? null : () => _load(),
              icon: const Icon(Icons.refresh)),
          ]),
          if (!widget.floating) ...[
          const SizedBox(height: 4),
          EngiText('Your engineering conversations', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _opening ? null : _newMessage,
            icon: const Icon(Icons.edit_square, size: 20),
            label: const EngiText('New Message'),
            style: FilledButton.styleFrom(backgroundColor: theme.colorScheme.secondary,
              foregroundColor: theme.colorScheme.onSecondary),
          ),
          ],
          SizedBox(height: widget.floating ? 4 : 12),
          TextField(controller: _search, onChanged: (_) => setState(() {}),
            decoration: InputDecoration(hintText: context.tr(widget.floating ? 'Search chats...' : 'Search name or @username...'), prefixIcon: const Icon(Icons.search, size: 20), isDense: true,
              suffixIcon: query.isEmpty ? null : IconButton(tooltip: 'Clear chat search', onPressed: () => setState(_search.clear), icon: const Icon(Icons.close, size: 18)),
              fillColor: theme.colorScheme.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(EngiRadius.lg)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(EngiRadius.lg), borderSide: BorderSide(color: theme.colorScheme.outlineVariant)))),
          SizedBox(height: widget.floating ? 10 : 18),
          Row(children: [
            Expanded(child: EngiText('CONVERSATIONS', style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 1.2, fontWeight: FontWeight.w700, color: theme.colorScheme.onSurfaceVariant))),
            Text('${chats.length}', style: theme.textTheme.labelSmall),
          ]),
        ],
      )),
      if (_loading) const LinearProgressIndicator(minHeight: 2),
      if (_error != null) Padding(padding: const EdgeInsets.all(12), child: Text(_error!, style: TextStyle(color: theme.colorScheme.error))),
      Expanded(child: chats.isEmpty
        ? _ChatEmpty(icon: query.isNotEmpty ? Icons.search_off : Icons.chat_bubble_outline,
            title: _loading ? 'Loading conversations…' : query.isNotEmpty ? 'No matching chats.' : 'No messages yet',
            description: query.isNotEmpty ? 'Try another name or clear the search.' : 'Choose New Message to find a member and start a conversation.')
        : ListView.builder(primary: false, padding: const EdgeInsets.symmetric(horizontal: 12),
          itemCount: chats.length, itemBuilder: (context, index) {
            final chat = chats[index];
            final other = chat.otherParticipant(widget.viewerId);
            final last = chat.lastMessage;
            final preview = last?.type == ChatMessageType.listing
                ? last?.listing?.title ?? 'Listing unavailable'
                : sharedProjectMessageId(last?.body ?? '') != null
                  ? (context.isArabic ? 'مشروع هندسي مشارك' : 'Shared a project')
                  : communityPostMessageId(last?.body ?? '') != null
                    ? (context.isArabic ? 'منشور مشارك' : 'Shared a post') : last?.body ?? '';
            final selected = _selected?.id == chat.id;
            final accent = theme.colorScheme.secondary;
            final stamp = _chatDate(context, chat.updatedAt);
            return Padding(padding: const EdgeInsets.only(bottom: 6), child: Material(
              color: selected ? accent.withValues(alpha: .11) : Colors.transparent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EngiRadius.md),
                side: BorderSide(color: selected ? accent.withValues(alpha: .4) : Colors.transparent)),
              child: InkWell(borderRadius: BorderRadius.circular(EngiRadius.md),
                onTap: () => setState(() => _selected = chat),
                child: Padding(padding: EdgeInsets.all(widget.floating ? 8 : 12), child: Row(children: [
                  ProfileAvatar(name: other.name, url: other.avatarUrl, radius: widget.floating ? 18 : 20),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(other.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: selected || chat.unreadCount > 0 ? FontWeight.w700 : FontWeight.w500))),
                      const SizedBox(width: 6),
                      Text(stamp, style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                    ]),
                    const SizedBox(height: 5),
                    Row(children: [
                      Expanded(child: Text(last?.isMine(widget.viewerId) == true ? '${context.tr('You')}: $preview' : preview,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant))),
                      if (chat.unreadCount > 0) ...[const SizedBox(width: 4), Badge(backgroundColor: accent, label: Text('${chat.unreadCount}'))],
                    ]),
                  ])),
                ])),
              ),
            ));
          })),
      if (_more) TextButton(onPressed: _loading ? null : () => _load(older: true), child: const EngiText('Load more conversations')),
    ]));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(padding: EdgeInsets.all(widget.floating ? 0 : 12), child: Card(
      margin: widget.floating ? EdgeInsets.zero : null,
      elevation: widget.floating ? 0 : 2, shadowColor: theme.colorScheme.primary.withValues(alpha: .18),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(widget.floating ? 0 : EngiRadius.lg),
        side: BorderSide(color: widget.floating ? Colors.transparent : theme.colorScheme.outlineVariant)),
      child: LayoutBuilder(builder: (context, area) {
        final wide = area.maxWidth >= (widget.floating ? 600 : 690);
        final selected = _selected;
        final chat = selected == null
          ? ColoredBox(color: _chatSurface(theme), child: const _ChatEmpty(
              icon: Icons.forum_outlined, title: 'Choose a conversation',
              description: 'Select a chat to continue exchanging ideas and discussing components.'))
          : ConversationPane(key: ValueKey(selected.id), conversation: selected,
              viewerId: widget.viewerId, repository: _repository, realtime: widget.realtime,
              onOpenListing: _openSharedListing, onOpenProject: widget.onOpenProject,
              onChanged: () {
                widget.onUnreadChanged?.call();
                if (!_loading) _load();
              },
              onBack: wide ? null : () => setState(() => _selected = null));
        if (widget.floating) {
          // Keep the conversation element in the same slot when resizing the window.
          final showInbox = wide || selected == null;
          final showChat = wide || selected != null;
          final inboxWidth = wide ? (area.maxWidth >= 1000 ? 300.0 : 235.0) : area.maxWidth;
          return Row(children: [
            Offstage(offstage: !showInbox, child: SizedBox(width: showInbox ? inboxWidth : 0, child: showInbox ? _inbox() : const SizedBox.shrink())),
            if (wide) VerticalDivider(width: 1, color: theme.colorScheme.outlineVariant) else const SizedBox.shrink(),
            Expanded(child: showChat ? chat : const SizedBox.shrink()),
          ]);
        }
        if (!wide) return selected == null ? _inbox() : chat;
        return Row(children: [
          SizedBox(width: area.maxWidth >= 1000 ? 340 : 300, child: _inbox()),
          VerticalDivider(width: 1, color: theme.colorScheme.outlineVariant),
          Expanded(child: chat),
        ]);
      }),
    ));
  }
}

Color _inboxSurface(ThemeData theme) => theme.brightness == Brightness.light
    ? Color.lerp(theme.colorScheme.surface, Colors.white, .53)!
    : theme.colorScheme.surface;

Color _chatSurface(ThemeData theme) => theme.brightness == Brightness.light
    ? Color.lerp(theme.scaffoldBackgroundColor, Colors.white, .63)!
    : theme.scaffoldBackgroundColor;

String _chatDate(BuildContext context, DateTime value) {
  final local = value.toLocal();
  return DateUtils.isSameDay(local, DateTime.now())
      ? TimeOfDay.fromDateTime(local).format(context)
      : MaterialLocalizations.of(context).formatShortDate(local);
}

class _ChatEmpty extends StatelessWidget {
  const _ChatEmpty({required this.icon, required this.title, required this.description});
  final IconData icon;
  final String title, description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(child: SingleChildScrollView(primary: false, padding: const EdgeInsets.all(24),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 360),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 76, height: 76,
            decoration: BoxDecoration(color: theme.colorScheme.secondary.withValues(alpha: .10), borderRadius: BorderRadius.circular(24)),
            child: Icon(icon, size: 34, color: theme.colorScheme.secondary)),
          const SizedBox(height: 20),
          EngiText(title, textAlign: TextAlign.center, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          EngiText(description, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ]),
      ),
    ));
  }
}

String _dayLabel(BuildContext context, DateTime date) {
  final local = date.toLocal();
  final today = DateTime.now();
  if (DateUtils.isSameDay(local, today)) return 'Today';
  if (DateUtils.isSameDay(local, DateTime(today.year, today.month, today.day - 1))) return 'Yesterday';
  return MaterialLocalizations.of(context).formatFullDate(local);
}

String _messageError(Object error) =>
    error is AuthApiException ? error.message : 'Could not load messages. Please retry.';

class ConversationPane extends StatefulWidget {
  const ConversationPane({super.key, required this.conversation, required this.viewerId,
    required this.repository, this.onBack, this.onChanged, this.realtime, this.onOpenListing, this.onOpenProject});
  final ChatConversation conversation;
  final String viewerId;
  final MessagingRepository repository;
  final VoidCallback? onBack, onChanged;
  final ValueChanged<String>? onOpenListing;
  final ValueChanged<HardwareProject>? onOpenProject;
  final MessagingRealtime? realtime;
  @override
  State<ConversationPane> createState() => _ConversationPaneState();
}

class _ConversationPaneState extends State<ConversationPane> with WidgetsBindingObserver {
  final _draft = TextEditingController();
  final _scroll = ScrollController();
  final _viewportKey = GlobalKey();
  final _bubbleKeys = <String, GlobalKey>{};
  bool _readCheckQueued = false;
  List<ChatMessage> _messages = [];
  String? _cursor, _error, _pendingId;
  bool _loading = true, _sending = false, _more = false, _reading = false;
  bool _requesting = false;
  int _mutationVersion = 0;
  Timer? _refreshTimer, _typingExpiry;
  StreamSubscription<Map<String, dynamic>>? _events;
  bool _online = false, _typing = false, _blocked = false, _blockedByMe = false, _safetyBusy = false;
  bool _safetyLoading = false;
  int _safetyVersion = 0;
  DateTime? _lastTyping;
  SharedListing? _pendingListing;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    unawaited(_loadSafety());
    _events = widget.realtime?.events.listen(_onRealtime);
    widget.realtime?.watch(widget.conversation.id);
    _refreshTimer = Timer.periodic(_refreshInterval, (_) {
      if (!mounted || _sending || _reading || !_canRefresh(context)) return;
      unawaited(_loadSafety());
      // Do not move the reader away from older messages they are viewing.
      if (_scroll.hasClients && _scroll.position.pixels > 80) {
        _queueVisibleRead();
        return;
      }
      unawaited(_load(silent: true));
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refreshTimer?.cancel();
    _typingExpiry?.cancel();
    unawaited(_events?.cancel());
    widget.realtime?.unwatch(widget.conversation.id);
    _draft.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool older = false, bool silent = false}) async {
    if (_requesting || (older && !_more)) return;
    _requesting = true;
    final version = _mutationVersion;
    if (!silent) setState(() { _loading = true; _error = null; });
    try {
      final limit = silent ? (_messages.length + 30).clamp(30, 100).toInt() : 30;
      final page = await widget.repository.history(widget.conversation.id,
        limit: limit, before: older ? _cursor : null);
      if (!mounted || version != _mutationVersion) return;
      setState(() {
        if (silent) {
          // Retain older pages only when the new page overlaps our history,
          // otherwise reset to a contiguous page and let the user load older.
          final overlap = page.items.isEmpty ? -1 :
            _messages.indexWhere((message) => message.id == page.items.last.id);
          final tail = page.hasMore && overlap >= 0
              ? _messages.skip(overlap + 1).toList() : <ChatMessage>[];
          final combined = {for (final m in page.items) m.id: m,
            for (final m in tail) m.id: m};
          _messages = combined.values.toList();
          if (tail.isEmpty) {
            _cursor = page.nextCursor;
            _more = page.hasMore;
          }
        } else {
          final combined = {if (older) for (final m in _messages) m.id: m,
            for (final m in page.items) m.id: m};
          _messages = combined.values.toList();
          _cursor = page.nextCursor;
          _more = page.hasMore;
        }
      });
    } catch (error) {
      if (mounted && !silent) setState(() => _error = _messageError(error));
    } finally {
      _requesting = false;
      if (mounted) {
        if (!silent) setState(() => _loading = false);
        _queueVisibleRead();
      }
    }
  }

  void _onRealtime(Map<String, dynamic> event) {
    if (!mounted) return;
    final type = event['type'];
    if (type == 'disconnected') {
      _typingExpiry?.cancel();
      setState(() { _online = false; _typing = false; });
      return;
    }
    if (type == 'ready') {
      setState(() {});
      if (_canRefresh(context)) {
        unawaited(_load(silent: true));
        unawaited(_loadSafety());
      }
      return;
    }
    if (event['conversationId'] != widget.conversation.id) return;
    if (type == 'presence') {
      setState(() {
        _online = event['online'] == true;
        if (!_online) _typing = false;
      });
    }
    if (type == 'typing' && !_blocked && _canRefresh(context)) {
      _typingExpiry?.cancel();
      setState(() { _typing = true; _online = true; });
      _typingExpiry = Timer(const Duration(seconds: 4), () {
        if (mounted) setState(() => _typing = false);
      });
    }
    if (type == 'changed' && _canRefresh(context)) {
      unawaited(_loadSafety());
      if (!_sending && !_reading &&
          (!_scroll.hasClients || _scroll.position.pixels <= 80)) {
        unawaited(_load(silent: true));
      }
    }
  }

  Future<void> _loadSafety() async {
    if (_safetyLoading || _safetyBusy) return;
    _safetyLoading = true;
    final version = _safetyVersion;
    try {
      final result = await widget.repository.safety(widget.conversation.id);
      if (!mounted || version != _safetyVersion) return;
      setState(() {
        _blocked = result.blocked;
        _blockedByMe = result.blockedByMe;
        if (_blocked) { _online = false; _typing = false; }
      });
    } catch (_) {
      // The server always enforces blocking even when the UI is stale.
    } finally {
      _safetyLoading = false;
    }
  }

  Future<void> _toggleBlock() async {
    if (_safetyBusy) return;
    final block = !_blockedByMe;
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: EngiText(block ? 'Block member?' : 'Unblock member?'),
      content: Text(block ? 'Neither member can send new messages in this conversation. Previous history remains available.' :
        'Remove your block. Messaging is available only if neither member is blocking the other.'),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const EngiText('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: EngiText(block ? 'Block' : 'Unblock'))],
    ));
    if (!mounted || confirmed != true || _safetyBusy) return;
    _safetyVersion++;
    setState(() => _safetyBusy = true);
    try {
      final result = await widget.repository.setBlock(widget.conversation.id, block);
      if (!mounted) return;
      setState(() {
        _blocked = result.blocked; _blockedByMe = result.blockedByMe;
        if (_blocked) { _online = false; _typing = false; }
      });
      widget.realtime?.watch(widget.conversation.id);
      widget.onChanged?.call();
    } catch (error) {
      if (mounted) setState(() => _error = _messageError(error));
    } finally {
      if (mounted) setState(() => _safetyBusy = false);
    }
  }

  Future<void> _report() async {
    final result = await showDialog<({String reason, String detail})>(
      context: context, builder: (_) => const ReportMemberDialog());
    if (result == null || !mounted || _safetyBusy) return;
    setState(() => _safetyBusy = true);
    try {
      final open = await widget.repository.report(widget.conversation.id, result.reason, result.detail);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(open ? 'Report received for moderator review.' : 'Your earlier report has already been reviewed.')));
      }
    } catch (error) {
      if (mounted) setState(() => _error = _messageError(error));
    } finally {
      if (mounted) setState(() => _safetyBusy = false);
    }
  }

  Future<void> _pickListing() async {
    if (_blocked || _sending || _pendingId != null) return;
    final listing = await showDialog<SharedListing>(context: context,
      builder: (_) => ShareListingDialog(repository: widget.repository));
    if (mounted && listing != null && !_blocked && _pendingId == null) {
      setState(() => _pendingListing = listing);
    }
  }

  void _draftChanged(String text) {
    setState(() {});
    final now = DateTime.now();
    if (!_blocked && text.trim().isNotEmpty && _canAcknowledge(context) &&
        (_lastTyping == null || now.difference(_lastTyping!).inMilliseconds >= 1000)) {
      _lastTyping = now;
      widget.realtime?.typing(widget.conversation.id);
    }
  }

  Future<void> _send() async {
    final text = _draft.text.trim();
    final listing = _pendingListing;
    if (_blocked || _safetyBusy || _sending || _loading || _reading ||
        (text.isEmpty && listing == null) || text.runes.length > 2000) {
      return;
    }
    _mutationVersion++;
    final key = _pendingId ?? newClientMessageId();
    setState(() { _pendingId = key; _sending = true; _error = null; });
    try {
      final sent = listing == null
          ? await widget.repository.sendText(widget.conversation.id, clientMessageId: key, body: text)
          : await widget.repository.shareListing(widget.conversation.id, clientMessageId: key,
              listingId: listing.id, body: text);
      if (!mounted) return;
      setState(() {
        _messages = [sent, ..._messages.where((m) => m.id != sent.id)];
        _pendingId = null;
        _pendingListing = null;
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

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _queueVisibleRead();
    }
  }

  void _queueVisibleRead() {
    if (!mounted || _readCheckQueued) return;
    _readCheckQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _readCheckQueued = false;
      if (!mounted || !_canAcknowledge(context) || _reading || _loading ||
          _sending || _requesting) {
        return;
      }
      final viewport = _viewportKey.currentContext?.findRenderObject();
      if (viewport is! RenderBox || !viewport.attached || !viewport.hasSize) return;
      final bounds = viewport.localToGlobal(Offset.zero) & viewport.size;
      final ids = <String>[];
      for (final message in _messages) {
        if (message.isMine(widget.viewerId) || message.readAt != null) continue;
        final bubble = _bubbleKeys[message.id]?.currentContext?.findRenderObject();
        if (bubble is! RenderBox || !bubble.attached || !bubble.hasSize) continue;
        final rect = bubble.localToGlobal(Offset.zero) & bubble.size;
        final overlap = bounds.intersect(rect);
        final targetHeight = rect.height.clamp(0.0, bounds.height);
        if (!overlap.isEmpty && targetHeight > 0 && overlap.height >= targetHeight * .5) {
          ids.add(message.id);
        }
      }
      if (ids.isNotEmpty) unawaited(_acknowledge(ids, automatic: true));
    });
    // A timer or scroll notification can arrive between rendered frames.
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _markLoadedRead() => _acknowledge(
    _messages.where((m) => !m.isMine(widget.viewerId) && m.readAt == null)
      .map((m) => m.id).toList(),
  );

  Future<void> _acknowledge(List<String> ids, {bool automatic = false}) async {
    if (_reading || _loading || _sending || _requesting || ids.isEmpty) return;
    _mutationVersion++;
    setState(() {
      _reading = true;
      if (!automatic) _error = null;
    });
    try {
      for (var i = 0; i < ids.length; i += 100) {
        if (automatic && !_canAcknowledge(context)) break;
        final batch = ids.skip(i).take(100).toList();
        await widget.repository.markRead(widget.conversation.id, batch);
        if (!mounted) return;
        final confirmed = batch.toSet();
        final acknowledgedAt = DateTime.now().toUtc();
        setState(() {
          // The server acknowledged these IDs; use a provisional local timestamp
          // until the next history response provides the authoritative readAt.
          _messages = _messages.map((m) => confirmed.contains(m.id) && m.readAt == null
            ? ChatMessage(id: m.id, conversationId: m.conversationId,
                senderId: m.senderId, clientMessageId: m.clientMessageId,
                type: m.type, body: m.body, createdAt: m.createdAt,
                readAt: acknowledgedAt, listing: m.listing)
            : m).toList();
        });
      }
      if (mounted) widget.onChanged?.call();
    } catch (error) {
      if (mounted && !automatic) setState(() => _error = _messageError(error));
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  KeyEventResult _composerKey(FocusNode node, KeyEvent event) {
    if (event.logicalKey != LogicalKeyboardKey.enter &&
        event.logicalKey != LogicalKeyboardKey.numpadEnter) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    final composing = _draft.value.composing;
    if (keyboard.isShiftPressed || keyboard.isControlPressed ||
        keyboard.isAltPressed || keyboard.isMetaPressed ||
        (composing.isValid && !composing.isCollapsed)) {
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent) unawaited(_send());
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final other = widget.conversation.otherParticipant(widget.viewerId);
    final hasUnread = _messages.any((m) => !m.isMine(widget.viewerId) && m.readAt == null);
    final unreadIds = _messages.where((m) => !m.isMine(widget.viewerId) && m.readAt == null).map((m) => m.id).toSet();
    _bubbleKeys.removeWhere((id, _) => !unreadIds.contains(id));
    return Column(children: [
      ColoredBox(color: _inboxSurface(theme), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12), child: Row(children: [
        if (widget.onBack != null) IconButton(tooltip: 'Back to messages', onPressed: widget.onBack, icon: const Icon(Icons.arrow_back)),
        Stack(clipBehavior: Clip.none, children: [
          ProfileAvatar(name: other.name, url: other.avatarUrl, radius: 20),
          if (!_blocked && _online) Positioned(right: 0, bottom: 0, child: Container(
            width: 13, height: 13, decoration: BoxDecoration(
              color: const Color(0xFF24965B), shape: BoxShape.circle,
              border: Border.all(color: _inboxSurface(theme), width: 2)),
          )),
        ]),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(other.name, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          if (_typing && !_blocked) const _TypingDots()
          else EngiText(_blocked ? 'Messaging blocked' :
            widget.realtime == null ? 'Direct conversation' :
            !widget.realtime!.connected ? 'Connecting…' : _online ? 'Online' : 'Offline',
            style: theme.textTheme.bodySmall?.copyWith(
              color: !_blocked && (_typing || _online) ? theme.colorScheme.secondary : theme.colorScheme.onSurfaceVariant)),
        ])),
        IconButton(tooltip: 'Mark loaded messages read',
          onPressed: hasUnread && !_reading && !_loading && !_sending ? _markLoadedRead : null,
          icon: const Icon(Icons.done_all)),
        IconButton(tooltip: 'Refresh messages', onPressed: _loading || _sending || _reading ? null : () => _load(),
          icon: const Icon(Icons.refresh)),
        PopupMenuButton<String>(tooltip: 'Conversation options', enabled: !_safetyBusy,
          onSelected: (value) { if (value == 'report') { unawaited(_report()); } else { unawaited(_toggleBlock()); } },
          itemBuilder: (_) => [
            PopupMenuItem(value: 'block', child: EngiText(_blockedByMe ? 'Unblock member' : 'Block member')),
            const PopupMenuItem(value: 'report', child: EngiText('Report member')),
          ]),
      ]))),
      const Divider(height: 1),
      if (_loading || _reading) const LinearProgressIndicator(minHeight: 2),
      if (_error != null) Padding(padding: const EdgeInsets.all(8), child: Text(_error!, style: TextStyle(color: theme.colorScheme.error))),
      Expanded(child: ColoredBox(key: _viewportKey, color: _chatSurface(theme),
        child: _messages.isEmpty && !_loading
          ? const _ChatEmpty(icon: Icons.waving_hand_outlined, title: 'Start the conversation.', description: 'Say hello or ask about an engineering component.')
          : NotificationListener<ScrollEndNotification>(
            onNotification: (_) { _queueVisibleRead(); return false; },
            child: ListView.builder(controller: _scroll, reverse: true, primary: false,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18), itemCount: _messages.length + (_more ? 1 : 0),
            itemBuilder: (context, index) => index == _messages.length
              ? Center(child: TextButton(onPressed: _loading || _sending || _reading ? null : () => _load(older: true), child: const EngiText('Load older messages')))
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (index + 1 < _messages.length
                    ? !DateUtils.isSameDay(_messages[index].createdAt.toLocal(), _messages[index + 1].createdAt.toLocal())
                    : !_more)
                  Padding(padding: const EdgeInsets.only(top: 6, bottom: 16), child: Center(child: DecoratedBox(
                    decoration: BoxDecoration(color: _inboxSurface(theme), borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: theme.colorScheme.outlineVariant)),
                    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      child: Text(_dayLabel(context, _messages[index].createdAt), style: theme.textTheme.labelSmall)),
                  ))),
                _MessageBubble(
                  key: unreadIds.contains(_messages[index].id)
                    ? _bubbleKeys.putIfAbsent(_messages[index].id, GlobalKey.new)
                    : ValueKey(_messages[index].id),
                  message: _messages[index], mine: _messages[index].isMine(widget.viewerId),
                  onOpenListing: widget.onOpenListing, onOpenProject: widget.onOpenProject),
              ]),
            ),
          ),
        ),
      ),
      const Divider(height: 1),
      if (_pendingId != null && !_sending)
        Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Row(children: [
          const Expanded(child: EngiText('Send not confirmed. Retry with the same message ID.')),
          TextButton(onPressed: () => setState(() { _pendingId = null; _pendingListing = null; _draft.clear(); }), child: const EngiText('Discard draft')),
        ])),
      if (_blocked) Padding(padding: const EdgeInsets.all(16), child: Column(children: [
        Icon(Icons.block, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(height: 6),
        EngiText(_blockedByMe ? 'You blocked this member.' : 'Messaging is unavailable in this conversation.',
          textAlign: TextAlign.center, style: theme.textTheme.titleSmall),
        const SizedBox(height: 4),
        EngiText('Your existing messages are still available.', textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
        if (_blockedByMe) ...[
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _safetyBusy ? null : _toggleBlock, child: const EngiText('Unblock member')),
        ],
      ])),
      if (!_blocked && _pendingListing != null) Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(children: [
          SharedListingThumbnail(listing: _pendingListing!),
          const SizedBox(width: 8),
          Expanded(child: Text(_pendingListing!.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
          IconButton(tooltip: 'Remove shared listing', onPressed: _pendingId != null ? null :
            () => setState(() => _pendingListing = null), icon: const Icon(Icons.close)),
        ])),
      if (!_blocked) ColoredBox(color: _inboxSurface(theme), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12), child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        IconButton(tooltip: 'Share listing', onPressed: _blocked || _sending || _pendingId != null ? null : _pickListing,
          icon: const Icon(Icons.add_circle_outline)),
        Expanded(child: Focus(onKeyEvent: _composerKey, child: TextField(key: const ValueKey('chat-draft'), controller: _draft,
          readOnly: _pendingId != null || _blocked, minLines: 1, maxLines: 4, maxLength: 2000,
          decoration: InputDecoration(hintText: context.tr('Write a message…'), counterText: '', isDense: true,
            fillColor: _chatSurface(theme),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide(color: theme.colorScheme.outlineVariant)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide(color: theme.colorScheme.secondary, width: 1.5))),
          onChanged: _draftChanged))),
        const SizedBox(width: 8),
        IconButton.filled(style: IconButton.styleFrom(backgroundColor: theme.colorScheme.secondary, foregroundColor: theme.colorScheme.onSecondary, minimumSize: const Size(48, 48)), tooltip: _pendingId == null ? 'Send message' : 'Retry message',
          onPressed: _blocked || _safetyBusy || _sending || _loading || _reading ||
            (_draft.text.trim().isEmpty && _pendingListing == null) ? null : _send,
          icon: _sending ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send_outlined)),
      ]))),
    ]);
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({super.key, required this.message, required this.mine, this.onOpenListing, this.onOpenProject});
  final ChatMessage message;
  final bool mine;
  final ValueChanged<String>? onOpenListing;
  final ValueChanged<HardwareProject>? onOpenProject;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = mine ? theme.colorScheme.secondary : _inboxSurface(theme);
    final ink = mine ? theme.colorScheme.onSecondary : theme.colorScheme.onSurface;
    final time = TimeOfDay.fromDateTime(message.createdAt.toLocal()).format(context);
    final postId = message.type == ChatMessageType.text ? communityPostMessageId(message.body) : null;
    final projectId = message.type == ChatMessageType.text
      ? sharedProjectMessageId(message.body) : null;
    return Align(alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width < 600 ? 240 : 420),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: color,
          borderRadius: BorderRadius.only(topLeft: const Radius.circular(16), topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(mine ? 16 : 4), bottomRight: Radius.circular(mine ? 4 : 16)),
          border: mine ? null : Border.all(color: theme.colorScheme.outlineVariant),
          boxShadow: [BoxShadow(color: theme.colorScheme.primary.withValues(alpha: .055), blurRadius: 8, offset: const Offset(0, 2))]),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (message.type == ChatMessageType.listing) ...[
            if (message.listing != null)
              SharedListingCard(listing: message.listing!, onTap: onOpenListing == null ? null :
                () => onOpenListing!(message.listing!.id))
            else Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.hide_image_outlined, color: ink),
              const SizedBox(width: 8),
              Flexible(child: EngiText('Listing unavailable', style: TextStyle(color: ink, fontWeight: FontWeight.w700))),
            ]),
            if (message.body.isNotEmpty) const SizedBox(height: 8),
          ],
          if (postId != null) TextButton.icon(onPressed: () => openCommunityView(context, postId: postId),
            icon: Icon(Icons.forum_outlined, color: ink), label: Text(context.tr('Community post'), style: TextStyle(color: ink)))
          else if (projectId != null) _SharedProjectPreview(key:ValueKey(projectId),
            projectId:projectId, ink:ink,onOpen: onOpenProject)
          else if (message.body.isNotEmpty) Text(message.body, style: TextStyle(color: ink)),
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

class _SharedProjectPreview extends StatefulWidget {
  const _SharedProjectPreview({super.key,required this.projectId,required this.ink,this.onOpen});
  final String projectId;
  final Color ink;
  final ValueChanged<HardwareProject>? onOpen;
  @override
  State<_SharedProjectPreview> createState() => _SharedProjectPreviewState();
}

class _SharedProjectPreviewState extends State<_SharedProjectPreview> {
  static const _repo = HardwareProjectsRepository();
  final _viewer = authSession.user;
  late final _project = _repo.detail(widget.projectId);

  @override
  Widget build(BuildContext context) => FutureBuilder<HardwareProject>(future:_project,builder:(context,snapshot) {
    if (!identical(_viewer,authSession.user)) return const SizedBox.shrink();
    final project = snapshot.data;
    final cover = project == null ? null : _repo.coverUrl(project);
    Widget placeholder() => ColoredBox(color:widget.ink.withValues(alpha:.1),
      child:Center(child:Icon(Icons.account_tree_outlined,color:widget.ink,size:24)));
    return SizedBox(width:260,child:InkWell(
      borderRadius:BorderRadius.circular(10),
      onTap:project == null ? null : () {
        final callback = widget.onOpen;
        if (callback != null) {
          callback(project);
        } else {
          Navigator.of(context).push<void>(MaterialPageRoute(builder:(_) =>
            HardwareProjectOverview(repository:_repo,project:project,mine:false)));
        }
      },
      child: Row(children:[
        ClipRRect(borderRadius:BorderRadius.circular(8),child:SizedBox(width:76,height:76,
          child:cover == null ? placeholder() : Image.network(cover,fit:BoxFit.cover,
            errorBuilder:(_,_,_) => placeholder()))),
        const SizedBox(width:10),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
          Text(context.isArabic ? 'مشروع هندسي' : 'Engineering project',style:TextStyle(color:widget.ink,fontSize:11)),
          const SizedBox(height:4),
          Text(project?.title ?? (snapshot.hasError
            ? (context.isArabic ? 'المشروع غير متاح' : 'Project unavailable')
            : (context.isArabic ? 'جارٍ التحميل...' : 'Loading project...')),
            maxLines:3,overflow:TextOverflow.ellipsis,style:TextStyle(color:widget.ink,fontWeight:FontWeight.w700)),
          if (project != null) Text(context.isArabic ? 'عرض المشروع' : 'View project',style:TextStyle(color:widget.ink,fontSize:12)),
        ])),
        if (project != null) Icon(Icons.chevron_right,size:18,color:widget.ink),
      ])));
  });
}

class _TypingDots extends StatefulWidget {
  const _TypingDots();
  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots> with SingleTickerProviderStateMixin {
  late final AnimationController _animation = AnimationController(vsync: this,
    duration: const Duration(milliseconds: 1100));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _animation.stop();
    } else if (!_animation.isAnimating) {
      _animation.repeat();
    }
  }

  @override
  void dispose() { _animation.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.secondary;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      EngiText('Typing', style: TextStyle(color: color, fontSize: 12)),
      const SizedBox(width: 4),
      AnimatedBuilder(animation: _animation, builder: (_, _) => Row(mainAxisSize: MainAxisSize.min,
        children: List.generate(3, (index) {
          final active = (_animation.value * 3).floor() == index;
          return Padding(padding: const EdgeInsets.symmetric(horizontal: 1.5),
            child: Transform.translate(offset: Offset(0, active ? -2 : 0),
              child: Container(width: 4, height: 4, decoration: BoxDecoration(
                color: color.withValues(alpha: active ? 1 : .45), shape: BoxShape.circle))));
        }))),
    ]);
  }
}
