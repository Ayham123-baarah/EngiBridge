import 'dart:async';
import '../services/social_refresh.dart';
import 'package:flutter/material.dart';
import '../design_system/widgets/engi_details_layout.dart';
import '../design_system/design_tokens.dart';
import '../services/profile_identity_repository.dart';
import 'messaging_activity_screen.dart' show notificationAge;
import '../design_system/widgets/profile_identity_header.dart';
import '../l10n/engi_localization.dart';
import '../models/profile_identity.dart';
import '../services/auth_session.dart';
import '../services/hardware_projects_repository.dart';

String _tr(BuildContext context, String en, String ar) => context.isArabic ? ar : en;

Future<void> showProjectReport(BuildContext context, HardwareProjectsRepository repo, String id, {String? commentId}) async {
  final viewer = authSession.user;
  final result = await showDialog<({String reason, String detail})>(context: context,
    builder: (_) => const _ProjectReportDialog());
  if (result == null || !context.mounted || !identical(viewer, authSession.user)) return;
  try {
    await repo.report(id, result.reason, result.detail, commentId: commentId);
    if (context.mounted && identical(viewer, authSession.user)) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content:
        Text(_tr(context, 'Report submitted for review.', 'تم إرسال البلاغ للمراجعة.'))));
    }
  } catch (_) {
    if (context.mounted && identical(viewer, authSession.user)) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content:
        Text(_tr(context, 'Could not submit report. Please retry.', 'تعذر إرسال البلاغ. حاول مجدداً.'))));
    }
  }
}

class _ProjectReportDialog extends StatefulWidget {
  const _ProjectReportDialog();
  @override
  State<_ProjectReportDialog> createState() => _ProjectReportDialogState();
}
class _ProjectReportDialogState extends State<_ProjectReportDialog> {
  final _detail = TextEditingController();
  String _reason = 'SPAM';
  @override
  void dispose() { _detail.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_tr(context, 'Report content', 'الإبلاغ عن المحتوى')),
    content: SizedBox(width: 380, child: SingleChildScrollView(child: Column(
      mainAxisSize: MainAxisSize.min, children: [
        DropdownButtonFormField<String>(initialValue: _reason, isExpanded: true,
          items: [
            for (final (value, en, ar) in [
              ('SPAM', 'Spam', 'محتوى مزعج'), ('HARASSMENT', 'Harassment', 'مضايقة'),
              ('FRAUD', 'Fraud', 'احتيال'),
              ('INTELLECTUAL_PROPERTY', 'Stolen project / intellectual property', 'سرقة مشروع / ملكية فكرية'),
              ('OTHER', 'Other', 'سبب آخر'),
            ]) DropdownMenuItem(value: value, child: Text(_tr(context, en, ar))),
          ],
          onChanged: (value) => setState(() => _reason = value ?? 'SPAM')),
        const SizedBox(height: 12),
        TextField(controller: _detail, maxLength: 500, maxLines: 3,
          decoration: InputDecoration(labelText: _tr(context, 'Details (optional)', 'التفاصيل (اختياري)'))),
      ]))),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const EngiText('Cancel')),
      FilledButton(onPressed: () => Navigator.pop(context, (reason: _reason, detail: _detail.text.trim())),
        child: Text(_tr(context, 'Submit report', 'إرسال البلاغ'))),
    ],
  );
}

class ProjectDiscussion extends StatefulWidget {
  const ProjectDiscussion({super.key, required this.repository, required this.projectId, this.onOpenProfile,this.focusCommentId,this.focusParentId});
  final HardwareProjectsRepository repository;
  final String projectId;
  final String? focusCommentId,focusParentId;
  final ValueChanged<String>? onOpenProfile;
  @override
  State<ProjectDiscussion> createState() => _ProjectDiscussionState();
}
class _ProjectDiscussionState extends State<ProjectDiscussion> {
  final _viewer = authSession.user;
  final _body = TextEditingController();
  final _focus = FocusNode();
  final _roots = <Map<String, dynamic>>[];
  final _replies = <String, List<Map<String, dynamic>>>{};
  final _replyPages = <String, int>{};
  final _moreReplies = <String, bool>{};
  final _expanded = <String>{};
  String? _replyTo, _replyName;
  int _page = 0, _totalCount = 0, _version = 0;
  late final SocialRefresh _live;
  final _targetKey = GlobalKey();
  final _sectionKey = GlobalKey();
  bool _focusing = false, _focusMissing = false;
  late final Future<String?> _avatar = _viewer == null ? Future.value(null) :
    const ProfileIdentityRepository().mine().then<String?>((p) => p.avatarUrl).catchError((Object _) => null);
  bool _more = false, _loading = false, _failed = false, _busy = false;
  bool get _current => mounted && identical(_viewer, authSession.user);
  @override
  void initState() {
    super.initState();
    unawaited(_initialLoad());
    _live=SocialRefresh(canRefresh:()=>_current && TickerMode.valuesOf(context).enabled &&
      !_loading && !_busy && !_focusing,refresh:_refreshDiscussion);
  }
  @override
  void dispose() { _live.dispose(); _body.dispose(); _focus.dispose(); super.dispose(); }

  Future<void> _initialLoad() async {
    final target = widget.focusCommentId;
    _focusing = target != null;
    await _load();
    if (target == null || !_current) return;
    final rootId = widget.focusParentId ?? target;
    while (_current && !_failed && !_busy && !_loading && _more && _page<20 &&
        !_roots.any((row)=>row['id']==rootId)) {
      await _load();
    }
    if (!_current) return;
    if (widget.focusParentId != null && _roots.any((row)=>row['id']==rootId)) {
      setState(()=>_expanded.add(rootId));
      await _load(parent:rootId);
      while (_current && !_failed && !_busy && !_loading && _moreReplies[rootId]==true &&
          (_replyPages[rootId]??0)<20 && !(_replies[rootId]??[]).any((row)=>row['id']==target)) {
        await _load(parent:rootId);
      }
    }
    if (!_current) return;
    final found = _roots.any((row)=>row['id']==target) ||
      (_replies[rootId]??[]).any((row)=>row['id']==target);
    setState(() { _focusing=false; _focusMissing=!found; });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_current) return;
      final targetContext = _targetKey.currentContext ?? _sectionKey.currentContext;
      if (targetContext != null) {
        unawaited(Scrollable.ensureVisible(targetContext,alignment:.25,
          duration:const Duration(milliseconds:300)));
      }
    });
  }

  Future<void> _refreshDiscussion() async {
    final version = _version;
    bool valid()=>_current && _version==version && !_busy && !_loading;
    final rootPages = (_page < 1 ? 1 : _page) + (_more ? 0 : 1);
    final open = _expanded.toList();
    var total = _totalCount;
    Future<({List<Map<String,dynamic>> rows,int page,bool more})> fetch(String? parent,int pages) async {
      final rows = <Map<String,dynamic>>[];
      var more=false, last=1;
      for (var page=1;page<=pages;page++) {
        final data=await widget.repository.comments(widget.projectId,page:page,parentId:parent);
        if (!valid()) return (rows:rows,page:last,more:more);
        total=data['totalCount'] as int? ?? total;
        rows.addAll(projectRows(data['items']));
        more=data['hasMore']==true; last=page;
        if (!more) break;
      }
      final ids=<Object?>{};
      return (rows:rows.where((row)=>ids.add(row['id'])).toList(),page:last,more:more);
    }
    final roots=await fetch(null,rootPages);
    if (!valid()) return;
    final rootIds=roots.rows.map((row)=>row['id']).toSet();
    final threads=<String,({List<Map<String,dynamic>> rows,int page,bool more})>{};
    for (final id in open) {
      if (!rootIds.contains(id)) continue;
      threads[id]=await fetch(id,(_replyPages[id]??1)+(_moreReplies[id]==true ? 0 : 1));
      if (!valid()) return;
    }
    if (!valid()) return;
    setState(() {
      _roots..clear()..addAll(roots.rows);
      _page=roots.page; _more=roots.more; _totalCount=total;
      _expanded.removeWhere((id)=>!rootIds.contains(id));
      _replies.removeWhere((id,_)=>!rootIds.contains(id));
      _replyPages.removeWhere((id,_)=>!rootIds.contains(id));
      _moreReplies.removeWhere((id,_)=>!rootIds.contains(id));
      for (final entry in threads.entries) {
        _replies[entry.key]=entry.value.rows;
        _replyPages[entry.key]=entry.value.page;
        _moreReplies[entry.key]=entry.value.more;
      }
    });
  }

  Future<void> _load({String? parent, bool reset = false}) async {
    if (!_current || _loading) return;
    _version++;
    setState(() { _loading = true; _failed = false; });
    try {
      final page = reset ? 1 : (parent == null ? _page : (_replyPages[parent] ?? 0)) + 1;
      final data = await widget.repository.comments(widget.projectId, page: page, parentId: parent);
      if (!_current) return;
      final items = projectRows(data['items']);
      setState(() {
        _totalCount = data['totalCount'] as int? ?? _totalCount;
        final list = parent == null ? _roots : _replies.putIfAbsent(parent, () => []);
        if (reset) list.clear();
        final ids = list.map((row) => row['id']).toSet();
        list.addAll(items.where((row) => ids.add(row['id'])));
        if (parent == null) {
          _page = page; _more = data['hasMore'] == true;
          if (reset) {
            final rootIds = _roots.map((row) => row['id']).toSet();
            _expanded.removeWhere((id) => !rootIds.contains(id));
            _replies.clear(); _replyPages.clear(); _moreReplies.clear(); _expanded.clear();
          }
        } else {
          _replyPages[parent] = page; _moreReplies[parent] = data['hasMore'] == true;
        }
      });
    } catch (_) {
      if (_current) setState(() => _failed = true);
    } finally {
      if (_current) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    if (!_current || _focusing || _busy || _loading || _body.text.trim().isEmpty) return;
    final parent = _replyTo;
    setState(() { _version++; _busy = true; });
    try {
      await widget.repository.comment(widget.projectId, _body.text.trim(), parentId: parent);
      if (!_current) return;
      _body.clear();
      setState(() { _replyTo = null; _replyName = null; });
      if (parent != null) {
        // Refresh the thread's authoritative reply count and reset its page.
        await _load(reset: true);
        if (!_current) return;
        setState(() => _expanded.add(parent));
        await _load(parent: parent, reset: true);
      } else {
        await _load(reset: true);
      }
    } catch (_) { _error(); }
    finally { if (_current) setState(() => _busy = false); }
  }

  void _error() {
    if (_current) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content:
        Text(_tr(context, 'Could not complete the action. Please retry.', 'تعذر تنفيذ العملية. حاول مجدداً.'))));
    }
  }

  Future<void> _delete(Map<String, dynamic> row) async {
    if (_focusing || _busy || _loading) return;
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(_tr(ctx, 'Delete comment?', 'حذف التعليق؟')),
      content: Text(_tr(ctx, 'Replies to this comment will also be hidden.', 'سيتم إخفاء الردود على هذا التعليق أيضاً.')),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const EngiText('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const EngiText('Delete'))],
    ));
    if (ok != true || !_current || _busy || _loading) return;
    setState(() { _version++; _busy = true; });
    try {
      final id = row['id'] as String;
      final parent = row['parentId'] as String?;
      await widget.repository.deleteComment(widget.projectId, id);
      if (!_current) return;
      setState(() {
        if (parent == null) {
          _roots.removeWhere((r) => r['id'] == id);
          _expanded.remove(id); _replies.remove(id); _replyPages.remove(id); _moreReplies.remove(id);
          if (_replyTo == id) { _replyTo = null; _replyName = null; }
        } else {
          _replies[parent]?.removeWhere((r) => r['id'] == id);
        }
      });
      await _load(reset: true);
      if (parent != null && _current) {
        setState(() => _expanded.add(parent));
        await _load(parent: parent, reset: true);
      }
    } catch (_) { _error(); }
    finally { if (_current) setState(() => _busy = false); }
  }

  Future<void> _like(Map<String,dynamic> row) async {
    if (!_current || _focusing || _busy || _loading) return;
    setState(() { _version++; _busy = true; });
    try {
      final result = await widget.repository.setCommentLiked(widget.projectId,row['id'] as String,row['liked'] != true);
      if (_current) {
        setState(() {
          row['liked'] = result['liked'];
          row['likeCount'] = result['count'];
        });
      }
    } catch (_) { _error(); }
    finally { if (_current) setState(() => _busy = false); }
  }

  Widget _comment(Map<String, dynamic> row, {String? root}) {
    final author = row['author'] as Map;
    final id = row['id'] as String;
    final authorId = author['id'] as String;
    final name = author['name'] as String;
    final count = row['replyCount'] as int? ?? 0;
    final mine = authorId == _viewer?.id;
    final date = DateTime.tryParse(row['createdAt']?.toString() ?? '')?.toLocal();
    return Padding(key:id==widget.focusCommentId ? _targetKey : ValueKey(id),padding: const EdgeInsets.symmetric(vertical: 9), child: Row(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        ProfileAvatar(name: name, url: ProfileIdentity.mediaUrl(author['avatarUrl']), radius: root == null ? 18 : 14),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            InkWell(onTap: widget.onOpenProfile == null ? null : () => widget.onOpenProfile!(authorId),
              child: Text(name, style: const TextStyle(fontWeight: FontWeight.w700))),
            if (date != null) Text(notificationAge(date, DateTime.now(), arabic: context.isArabic),
              style: Theme.of(context).textTheme.bodySmall),
          ]),
          const SizedBox(height: 4),
          Container(padding:id==widget.focusCommentId ? const EdgeInsets.all(8) : EdgeInsets.zero,
            decoration:id==widget.focusCommentId ? BoxDecoration(color:Theme.of(context).colorScheme.secondaryContainer,
              borderRadius:BorderRadius.circular(8)) : null,
            child:SelectableText(row['body'] as String)),
          Wrap(spacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            TextButton.icon(
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 6), foregroundColor: row['liked'] == true ? Theme.of(context).colorScheme.secondary : Theme.of(context).colorScheme.onSurfaceVariant),
              onPressed: _focusing || _busy || _loading ? null : () => _like(row),
              icon: Icon(row['liked'] == true ? Icons.favorite : Icons.favorite_border,size:15),
              label: Text((row['likeCount'] as int? ?? 0) == 0
                ? _tr(context,'Like','إعجاب') : '${row['likeCount']}')),
            if (root == null) TextButton(onPressed: _focusing || _busy || _loading ? null : () {
              setState(() { _replyTo = id; _replyName = name; });
              _focus.requestFocus();
            }, child: Text(_tr(context, 'Reply', 'رد'))),
            if (root == null && count > 0)
              TextButton(onPressed: _focusing || _loading || _busy ? null : () {
                final open = _expanded.contains(id);
                setState(() { _version++; if (open) { _expanded.remove(id); } else { _expanded.add(id); } });
                if (!open) _load(parent: id, reset: true);
              }, child: Text(_expanded.contains(id)
                ? _tr(context, 'Hide replies ($count)', 'إخفاء الردود ($count)')
                : _tr(context, 'View replies ($count)', 'عرض الردود ($count)'))),
          ]),
          if (root == null && _expanded.contains(id))
            Container(decoration: BoxDecoration(border: BorderDirectional(
              start: BorderSide(color: Theme.of(context).colorScheme.outlineVariant))),
              padding: const EdgeInsetsDirectional.only(start: 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final reply in _replies[id] ?? <Map<String,dynamic>>[]) _comment(reply, root: id),
                if (_moreReplies[id] == true) TextButton(onPressed: _focusing || _loading || _busy ? null : () => _load(parent: id),
                  child: const EngiText('Load more')),
                if (_failed) TextButton(onPressed: _focusing || _loading || _busy ? null : () => _load(parent: id, reset: true),
                  child: const EngiText('Retry')),
              ])),
        ])),
        PopupMenuButton<String>(enabled: !_focusing && !_busy && !_loading, onSelected: (value) {
          if (value == 'delete') { _delete(row); }
          else { showProjectReport(context, widget.repository, widget.projectId, commentId: id); }
        }, itemBuilder: (_) => [
          PopupMenuItem(value: mine ? 'delete' : 'report',
            child: Text(mine ? _tr(context, 'Delete', 'حذف') : _tr(context, 'Report', 'إبلاغ'))),
        ]),
      ]));
  }

  @override
  Widget build(BuildContext context) {
    if (!identical(_viewer, authSession.user)) return const SizedBox.shrink();
    return EngiDetailsPanel(key:_sectionKey,padding: const EdgeInsets.all(24), child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(width:38,height:38,decoration:BoxDecoration(
            color:EngiColors.accent.withValues(alpha:.12),borderRadius:BorderRadius.circular(10)),
            child:Icon(Icons.forum_outlined,color:Theme.of(context).colorScheme.secondary,size:21)),
          const SizedBox(width: 10),
          Expanded(child: Text(_tr(context, 'Project discussion ($_totalCount)', 'مناقشة المشروع ($_totalCount)'),
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontFamily:'EngiSerif',
              fontWeight:FontWeight.w700,color:Theme.of(context).colorScheme.primary))),
          if (!_failed) IconButton(tooltip: context.tr('Refresh'), onPressed: _focusing || _loading || _busy ? null : () => _load(reset: true),
            icon: const Icon(Icons.refresh)),
        ]),
        if (_loading || _focusing) const LinearProgressIndicator(minHeight: 2),
        if (_focusMissing) Text(_tr(context,'The comment is unavailable or outside the loaded pages.','التعليق غير متاح أو خارج الصفحات المحمّلة.')),
        if (_failed) TextButton(onPressed: _focusing || _loading || _busy ? null : () => _load(reset: true), child: const EngiText('Retry')),
        if (!_loading && !_failed && _roots.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Text(_tr(context,
            'No comments yet. Start the discussion.', 'لا توجد تعليقات بعد. ابدأ النقاش.'))),
        for (final row in _roots) _comment(row),
        if (_more) TextButton(onPressed: _focusing || _loading || _busy ? null : () => _load(), child: const EngiText('Load more')),
        const Divider(),
        if (_replyTo != null) Row(children: [
          Expanded(child: Text(_tr(context, 'Replying to $_replyName', 'رد على $_replyName'))),
          IconButton(onPressed: _busy ? null : () => setState(() { _replyTo = null; _replyName = null; }), icon: const Icon(Icons.close)),
        ]),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          FutureBuilder<String?>(future:_avatar,builder:(_,snapshot) => ProfileAvatar(
            name:_viewer?.name ?? 'EngiBridge',url:snapshot.data,radius:20)),
          const SizedBox(width:10),
          Expanded(child: TextField(controller: _body, focusNode: _focus, enabled: !_busy,
            maxLength: 2000, minLines: 1, maxLines: 4, onChanged: (_) => setState(() {}),
            decoration: InputDecoration(hintText: _tr(context, 'Write a comment…', 'اكتب تعليقاً…'), counterText: '', border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24),borderSide:BorderSide(color:Theme.of(context).colorScheme.outlineVariant))))),
          const SizedBox(width: 8),
          IconButton.filled(tooltip: _tr(context, 'Send comment', 'إرسال التعليق'),
            onPressed: _busy || _loading || _body.text.trim().isEmpty ? null : _send,
            icon: const Icon(Icons.send_outlined)),
        ]),
      ]));
  }
}
