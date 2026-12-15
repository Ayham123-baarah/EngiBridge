import '../l10n/engi_localization.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../services/auth_session.dart';
import '../services/hardware_projects_repository.dart';
import 'project_team_dialog.dart';
import 'community_activity_panel.dart';
import 'marketplace_orders_screen.dart';
import '../services/marketplace_repository.dart';
import '../design_system/widgets/engi_workspace_modal.dart';
import '../services/community_repository.dart';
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

/// Group by local calendar day, not elapsed 24-hour intervals.
String notificationDay(DateTime? date,DateTime now,{bool arabic=false}) {
  if(date==null)return arabic?'سابقاً':'Earlier';
  final local=date.toLocal(),today=now.toLocal();
  final days=DateTime.utc(today.year,today.month,today.day).difference(DateTime.utc(local.year,local.month,local.day)).inDays;
  if(days<=0)return arabic?'اليوم':'Today';
  if(days==1)return arabic?'أمس':'Yesterday';
  return arabic?'سابقاً':'Earlier';
}

/// Embedded workspace view. Read state is authoritative message readAt.
class MessagingActivityScreen extends StatefulWidget {
  const MessagingActivityScreen({super.key, required this.repository, this.realtime,
    this.moderation = false, this.onOpenConversation, this.unreadCount, this.onProjectInvitationsChanged, this.onClose, this.onReadChanged, this.communityUnread, this.onCommunityReadChanged, this.onOpenActivity});
  final MessagingRepository repository;
  final MessagingRealtime? realtime;
  final bool moderation;
  final ValueChanged<String>? onOpenConversation;
  final ValueListenable<int>? unreadCount, communityUnread;
  final VoidCallback? onCommunityReadChanged;
  final Future<void> Function(Map<String,dynamic>)? onOpenActivity;
  final VoidCallback? onProjectInvitationsChanged, onClose, onReadChanged;
  @override
  State<MessagingActivityScreen> createState() => _MessagingActivityScreenState();
}

class _MessagingActivityScreenState extends State<MessagingActivityScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true, _requesting = false, _unreadOnly = false, _resolving = false;
  String? _error;
  String _category = 'all';
  final _communityRepo = CommunityRepository();
  List<Map<String,dynamic>> _communityItems = [];
  String? _communitySnapshot;
  bool _communityLoading = false, _communityMarking = false, _communityFailed = false;
  Timer? _communityTimer;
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
      unawaited(_loadCommunity());
      _communityTimer = Timer.periodic(const Duration(seconds:8), (_) {
        if (mounted && messagingCanRefresh(WidgetsBinding.instance.lifecycleState) &&
            (ModalRoute.isCurrentOf(context) ?? false)) {
          unawaited(_loadCommunity());
        }
      });
      _events = widget.realtime?.events.listen((event) {
        if (mounted && messagingCanRefresh(WidgetsBinding.instance.lifecycleState) &&
            (event['type'] == 'changed' || event['type'] == 'ready')) {
          unawaited(_load(silent: true));
        }
        if (mounted && messagingCanRefresh(WidgetsBinding.instance.lifecycleState) &&
            (event['type'] == 'activity_changed' || event['type'] == 'ready')) {
          unawaited(_loadCommunity());
          unawaited(_loadInvitations());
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
    _communityTimer?.cancel();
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

  Future<void> _loadCommunity() async {
    if (_communityLoading || _communityMarking || widget.moderation || !mounted || !identical(authSession.user,_owner)) return;
    setState(() => _communityLoading = true);
    try {
      final result = await _communityRepo.activity();
      if (mounted && identical(authSession.user,_owner)) {
        setState(() {
          _communityItems = communityItems(result);
          _communitySnapshot = result['snapshot'] as String?;
          _communityFailed = false;
        });
      }
    } catch (_) {
      if (mounted && identical(authSession.user,_owner)) setState(() => _communityFailed = true);
    } finally {
      if (mounted) setState(() => _communityLoading = false);
    }
  }

  Future<void> _openActivity(Map<String,dynamic> item) async {
    if (!mounted || !identical(authSession.user,_owner)) return;
    if (item['unread']==true) {
      try {
        await _communityRepo.markActivityItemRead(item['id'] as String,item['createdAt'] as String);
        if (!mounted || !identical(authSession.user,_owner)) return;
        setState(() {
          _communityItems = _communityItems.map((row)=>row['id']==item['id'] &&
            row['createdAt']==item['createdAt'] ? {...row,'unread':false} : row).toList();
        });
        widget.onCommunityReadChanged?.call();
      } catch (_) { /* A temporary read failure must not block navigation. */ }
    }
    if (!mounted || !identical(authSession.user,_owner)) return;
    if (item['orderId'] is String) {
      await showEngiWorkspaceModal<void>(context, title: context.tr('Order details'),
        maxWidth: 760, maxHeight: 620, builder: (routeContext) => Column(children: [
          Row(children: [
            const SizedBox(width: 16),
            Expanded(child: EngiText('Order details', style: Theme.of(routeContext).textTheme.titleLarge)),
            IconButton(onPressed: () => Navigator.of(routeContext).pop(), icon: const Icon(Icons.close)),
          ]),
          Expanded(child: MarketplaceOrdersScreen(repository: const MarketplaceRepository(),
            focusOrderId: item['orderId'] as String)),
        ]));
      if (mounted) unawaited(_loadCommunity());
      return;
    }
    final open = widget.onOpenActivity;
    final hasTarget = item['projectId'] is String || item['listingId'] is String ||
      item['postId'] is String || item['kind'] == 'FOLLOW';
    if (open != null && hasTarget) { await open(item); }
    if (mounted) { unawaited(_loadCommunity()); }
  }

  Future<void> _markCommunityRead() async {
    final snapshot = _communitySnapshot;
    if (snapshot == null || _communityMarking || _communityLoading || !identical(authSession.user,_owner)) return;
    setState(() => _communityMarking = true);
    try {
      await _communityRepo.markActivityRead(snapshot);
      if (mounted && identical(authSession.user,_owner)) {
        setState(() => _communityItems = _communityItems.map((item) => {...item,'unread':false}).toList());
        widget.onCommunityReadChanged?.call();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(_text('Unable to mark activity as read.','تعذر تحديد النشاط كمقروء.'))));
      }
    } finally {
      if (mounted) {
        setState(() => _communityMarking = false);
        await _loadCommunity();
      }
    }
  }

  String _text(String en,String ar) => context.isArabic ? ar : en;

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
    final messages = _unreadOnly ? grouped.where((row) => row['readAt'] == null).toList() : grouped;
    final community = _unreadOnly ? _communityItems.where((row) => row['unread'] == true).toList() : _communityItems;
    final items = widget.moderation ? grouped : <Map<String,dynamic>>[
      if (_category == 'all' || _category == 'messages')
        for (final row in messages) {...row,'activitySource':'messages'},
      for (final row in community)
        if (_category == 'all' || _category == (row['category'] ?? 'community'))
          {...row,'activitySource':'community'},
    ];
    if (!widget.moderation) {
      items.sort((a,b) => ('${b['createdAt']}').compareTo('${a['createdAt']}'));
      if ((_category == 'all' || _category == 'projects') && (_pendingInvitations ?? 0) > 0) {
        items.insert(0,{'activitySource':'projects'});
      }
    }
    final displayItems=<Map<String,dynamic>>[];
    String? previousDay;
    final now=DateTime.now();
    for(final item in items){
      if(!widget.moderation && item['activitySource']!='projects'){
        final day=notificationDay(DateTime.tryParse('${item['createdAt']}'),now,arabic:context.isArabic);
        if(day!=previousDay){displayItems.add({'activitySource':'heading','label':day});previousDay=day;}
      }
      displayItems.add(item);
    }
    if (!active) return const Center(child: EngiText('Session ended.'));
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
                  if (!widget.moderation) {
                    unawaited(_loadInvitations());
                    unawaited(_loadCommunity());
                  }
                }, icon: const Icon(Icons.refresh)),
                if (widget.onClose != null) IconButton(tooltip: 'Close notifications', onPressed: widget.onClose, icon: const Icon(Icons.close)),
              ]),
              if (widget.onClose == null) EngiText(widget.moderation ? 'Review member reports without accessing private chats.' : 'Stay updated on engineering conversations and project invitations.'),
              if (!widget.moderation) ...[
                const SizedBox(height:6),
                Row(children:[
                  ChoiceChip(label:Text(_text('All','الكل')),selected:!_unreadOnly,
                    showCheckmark:false,onSelected:(_)=>setState(()=>_unreadOnly=false),visualDensity:VisualDensity.compact),
                  const SizedBox(width:6),
                  ChoiceChip(label:const EngiText('Unread'),selected:_unreadOnly,
                    showCheckmark:false,onSelected:(_)=>setState(()=>_unreadOnly=true),visualDensity:VisualDensity.compact),
                  const Spacer(),
                  PopupMenuButton<String>(tooltip:_text('Filter activity','تصفية النشاط'),
                    icon:Icon(Icons.tune,color:_category=='all'?theme.colorScheme.onSurfaceVariant:theme.colorScheme.secondary),
                    onSelected:(value)=>setState(()=>_category=value),
                    itemBuilder:(ctx)=>[for(final entry in {'all':_text('All activity','كل النشاط'),'community':_text('Community','المجتمع'),
                      'messages':_text('Messages','الرسائل'),'projects':_text('Projects','المشاريع'),
                      'marketplace':_text('Marketplace','السوق'),'system':_text('System & reports','النظام والبلاغات')}.entries)
                      CheckedPopupMenuItem(value:entry.key,checked:_category==entry.key,child:Text(entry.value))]),
                  PopupMenuButton<String>(tooltip:_text('Mark as read','تحديد كمقروء'),
                    icon:const Icon(Icons.done_all),onSelected:(value) {
                      if(value=='messages') { unawaited(_markRecentRead()); }
                      if(value=='community') { unawaited(_markCommunityRead()); }
                    },itemBuilder:(ctx)=>[
                      if(_category=='all'||_category=='messages') PopupMenuItem(value:'messages',
                        enabled:!_marking&&!_loading&&_items.any((r)=>r['readAt']==null),
                        child:Text(_text('Mark messages read','تحديد الرسائل كمقروءة'))),
                      if(_category!='messages') PopupMenuItem(value:'community',
                        enabled:!_communityMarking&&!_communityLoading&&_communityItems.any((r)=>r['unread']==true),
                        child:Text(_text('Mark all activity read','تحديد كل النشاط كمقروء'))),
                    ]),
                ]),
                if (_category != 'all') Padding(padding:const EdgeInsets.only(top:4),child:Text(_text('Filter: ','التصفية: ')+
                  ({'community':_text('Community','المجتمع'),'messages':_text('Messages','الرسائل'),'projects':_text('Projects','المشاريع'),
                    'marketplace':_text('Marketplace','السوق'),'system':_text('System & reports','النظام والبلاغات')}[_category] ?? ''),style:theme.textTheme.labelSmall)),
                Padding(padding:const EdgeInsets.only(top:4),child:_countLabel(
                    (_category=='all'||_category=='messages'?_items.where((r)=>r['readAt']==null).length:0)+
                    _communityItems.where((r)=>r['unread']==true &&
                      (_category=='all'||_category==(r['category']??'community'))).length+
                    (_category=='all'||_category=='projects'?(_pendingInvitations??0):0))),

              ],
            ])),
            const Divider(height: 1),
            if (_loading) const LinearProgressIndicator(minHeight: 2),
            if (_error != null) Padding(padding: const EdgeInsets.all(12), child: Text(_error!)),
            if (!widget.moderation && _communityLoading && _category != 'messages')
              const LinearProgressIndicator(minHeight:2),
            if (!widget.moderation && _communityFailed && _category != 'messages')
              TextButton(onPressed:_loadCommunity,child:Text(_text('Activity unavailable. Retry','تعذر تحميل النشاط. حاول مجدداً'))),
            Expanded(child: items.isEmpty
              ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(widget.moderation ? Icons.flag_outlined : Icons.notifications_none, size: 46, color: theme.colorScheme.secondary),
                const SizedBox(height: 12),
                EngiText(_loading ? 'Loading…' : widget.moderation ? 'No open reports' : _unreadOnly ? 'You are all caught up' : 'No notifications yet'),
              ])))
              : ListView.separated(padding: const EdgeInsets.symmetric(horizontal:10,vertical:8), itemCount: displayItems.length,
                separatorBuilder: (_, _) => const SizedBox(height: 2), itemBuilder: (context, index) {
                  final item = displayItems[index];
                  if(item['activitySource']=='heading') return Padding(padding:const EdgeInsetsDirectional.fromSTEB(8,10,8,4),child:Text(item['label'] as String,style:theme.textTheme.labelLarge?.copyWith(fontWeight:FontWeight.w700,color:theme.colorScheme.onSurfaceVariant)));
                  if (widget.moderation) {
                    return Card(child: ListTile(
                      title: Text('${item['reason']} · ${item['reportedName'] ?? item['reportedId']}'),
                      subtitle: Text('Reporter: ${item['reporterName'] ?? item['reporterId']}\n${item['detail']}\n${item['createdAt']}'),
                      trailing: TextButton(onPressed: _resolving ? null : () => _resolve(item['id'] as String), child: const EngiText('Resolve')),
                    ));
                  }
                  if (item['activitySource'] == 'community') {
                    return CommunityActivityTile(item:item,onOpen:widget.onOpenActivity == null ? null : _openActivity,
                      onReturned: () => unawaited(_loadCommunity()));
                  }
                  if (item['activitySource'] == 'projects') {
                    final pending = _pendingInvitations ?? 0;
                    return Material(color: pending > 0 ? theme.colorScheme.secondary.withValues(alpha:.09) : Colors.transparent,
                      borderRadius:BorderRadius.circular(12),child:ListTile(
                        leading:CircleAvatar(backgroundColor:theme.colorScheme.secondary.withValues(alpha:.12),
                          foregroundColor:theme.colorScheme.secondary,child:const Icon(Icons.group_add_outlined)),
                        title:const EngiText('Project invitations'),
                        subtitle:Text(pending > 0 ? _text('$pending pending','$pending قيد الانتظار') : context.tr('View your invitations')),
                        trailing:const Icon(Icons.chevron_right),onTap:_openProjectInvitations));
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
                    child: ListTile(dense:true,contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                      leading: ProfileAvatar(name: sender.name, url: sender.avatarUrl, radius: 22),
                      title: Text.rich(TextSpan(children:[TextSpan(text:sender.name,style:const TextStyle(fontWeight:FontWeight.w700)),TextSpan(text:' · $summary')]),maxLines:2,overflow:TextOverflow.ellipsis),
                      subtitle: date==null?null:Text(notificationAge(date,now,arabic:context.isArabic),style:theme.textTheme.bodySmall),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (unread) Icon(Icons.circle, size: 9, color: theme.colorScheme.secondary),
                        const SizedBox(width: 8), const Icon(Icons.chevron_right),
                      ]),
                      onTap: widget.onOpenConversation == null ? null : () => widget.onOpenConversation!(item['conversationId'] as String),
                    ));
                })),
            if (!widget.moderation && widget.onClose == null)
              Padding(padding: const EdgeInsets.all(12), child: Text(_text('Messages are grouped by conversation.','تُجمع الرسائل حسب المحادثة.'),textAlign:TextAlign.center)),
          ]),
        ),
      )),
    );
  });
}
