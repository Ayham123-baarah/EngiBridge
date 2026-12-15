import 'admin_section_widgets.dart';
import 'package:flutter/material.dart';
import '../l10n/engi_localization.dart';
import '../services/auth_session.dart';
import '../services/community_repository.dart';
import '../services/messaging_repository.dart';

class AdminReportsCenter extends StatefulWidget {
  const AdminReportsCenter({super.key, this.contentRepository, this.chatRepository});
  final CommunityRepository? contentRepository;
  final MessagingRepository? chatRepository;
  @override
  State<AdminReportsCenter> createState() => _AdminReportsCenterState();
}

class _AdminReportsCenterState extends State<AdminReportsCenter> {
  late final _content = widget.contentRepository ?? CommunityRepository();
  late final _chat = widget.chatRepository ?? MessagingRepository();
  final _viewer = authSession.user;
  String _scope = 'projects';
  bool _resolved = false, _loading = false, _failed = false, _busy = false, _more = false;
  int _page = 1;
  Map<String,int> _counts = {};
  List<Map<String,dynamic>> _rows = [];
  bool get _current => mounted && identical(authSession.user, _viewer);
  String _text(String en, String ar) => context.isArabic ? ar : en;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (!_current || _loading) return;
    setState(() { _loading = true; _failed = false; _rows = []; _more = false; });
    try {
      final results = await Future.wait([
        _content.reportPage(scope: _scope == 'chat' ? 'projects' : _scope,
          resolved: _scope != 'chat' && _resolved, page: _scope == 'chat' ? 1 : _page),
        _chat.reportPage(resolved: _scope == 'chat' && _resolved, page: _scope == 'chat' ? _page : 1),
      ]);
      if (!_current) return;
      final counts = results[0]['pendingCounts'] as Map;
      final selected = _scope == 'chat' ? results[1] : results[0];
      setState(() {
        _counts = {'projects': counts['projects'] as int, 'community': counts['community'] as int,
          'marketplace': counts['marketplace'] as int? ?? 0, 'chat': results[1]['pendingCount'] as int};
        _rows = communityItems(selected);
        _more = selected['hasMore'] == true;
      });
    } catch (_) {
      if (_current) setState(() => _failed = true);
    } finally {
      if (_current) setState(() => _loading = false);
    }
  }

  void _change({String? scope, bool? resolved, int? page}) {
    if (_loading || _busy) return;
    setState(() {
      if (scope != null) _scope = scope;
      if (resolved != null) _resolved = resolved;
      _page = page ?? 1;
    });
    _load();
  }

  String _kind(Object? kind) => switch (kind) {
    'LISTING' => _text('Marketplace listing', 'إعلان سوق'),
    'PROJECT' => _text('Project', 'مشروع'),
    'PROJ_COMMENT' => _text('Project comment', 'تعليق مشروع'),
    'POST' => _text('Community post', 'منشور مجتمع'),
    'COMMENT' => _text('Community comment', 'تعليق مجتمع'),
    _ => _text('Chat report', 'بلاغ محادثة'),
  };

  String _reason(Object? value) => switch (value) {
    'SPAM' => _text('Spam', 'محتوى مزعج'),
    'HARASSMENT' => _text('Harassment', 'مضايقة'),
    'FRAUD' => _text('Fraud', 'احتيال'),
    'INTELLECTUAL_PROPERTY' => _text('Intellectual property', 'ملكية فكرية'),
    'OTHER' => _text('Other', 'سبب آخر'),
    _ => value?.toString() ?? '—',
  };

  String _date(Object? value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return '—';
    return MaterialLocalizations.of(context).formatMediumDate(date);
  }

  Future<void> _resolve(Map<String,dynamic> row, {bool hide = false}) async {
    if (!_current || _busy || _loading || _resolved) return;
    final chat = _scope == 'chat';
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(chat ? _text('Resolve report?', 'إغلاق البلاغ؟') : hide
        ? _text('Hide reported content?', 'إخفاء المحتوى؟') : _text('Dismiss report?', 'رفض البلاغ؟')),
      content: Text(chat
        ? _text('This closes the report without suspending the reported member.', 'سيتم إغلاق البلاغ دون تعليق حساب العضو.')
        : hide ? (row['targetKind'] == 'PROJECT'
          ? _text('This unpublishes the project. It must be reviewed before being published again.', 'سيتم إلغاء نشر المشروع وإعادته للمراجعة قبل النشر مجدداً.')
          : _text('The reported content will no longer be public.', 'لن يظهر المحتوى المبلغ عنه للعموم.'))
        : _text('The reported content will remain unchanged.', 'سيبقى المحتوى المبلغ عنه دون تغيير.')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const EngiText('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(_text('Confirm','تأكيد'))),
      ],
    ));
    if (confirmed != true || !_current || _busy || _loading) return;
    setState(() => _busy = true);
    try {
      if (chat) {
        await _chat.resolveReport(row['id'] as String);
      } else {
        await _content.resolveReport(row['id'] as String, hide ? 'HIDE' : 'DISMISS');
      }
      if (!_current) return;
      // Rebase the page after removal so no pending row is skipped.
      _page = 1;
      await _load();
    } catch (_) {
      if (_current) setState(() => _failed = true);
    } finally {
      if (_current) setState(() => _busy = false);
    }
  }

  Future<void> _restoreListing(Map<String,dynamic> row, int revision) async {
    if (!_current || _busy || _loading || !_resolved) return;
    final form = GlobalKey<FormState>();
    var reason = '';
    final confirmed = await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(_text('Restore listing?','استعادة الإعلان؟')),
      content:SizedBox(width:480,child:SingleChildScrollView(child:Form(key:form,
        child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(_text('The listing will be public again with its existing photos, price and stock. The original report remains in history.',
            'سيعود الإعلان للسوق بصوره وسعره وكميته الحالية، وسيبقى البلاغ الأصلي في السجل.')),
          const SizedBox(height:12),
          TextFormField(maxLength:500,maxLines:3,
            decoration:InputDecoration(labelText:_text('Restoration reason','سبب الاستعادة')),
            validator:(value)=>(value?.trim().isEmpty??true)?_text('Enter a reason','أدخل سبب الاستعادة'):null,
            onSaved:(value)=>reason=value!.trim()),
        ])))),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const EngiText('Cancel')),
        FilledButton(onPressed:(){
          if (form.currentState?.validate()==true) {
            form.currentState!.save();
            Navigator.pop(ctx,true);
          }
        },child:Text(_text('Restore & publish','استعادة ونشر'))),
      ],
    ));
    if (confirmed!=true || !_current || _busy || _loading) return;
    setState(()=>_busy=true);
    try {
      await _content.restoreReportedListing(row['id'] as String,revision,reason);
      if (!mounted || !_current) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content:Text(
        _text('Listing restored and published.','تمت استعادة الإعلان ونشره.'))));
      await _load();
    } catch (_) {
      if (mounted && _current) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content:Text(
          _text('Unable to restore listing. Refresh and check its current status.','تعذرت استعادة الإعلان. حدّث الصفحة وتحقق من حالته.'))));
        await _load();
      }
    } finally {
      if (_current) setState(()=>_busy=false);
    }
  }

  Widget _report(Map<String,dynamic> row) {
    final chat = _scope == 'chat';
    final target = row['target'] as Map?;
    final author = target?['author'] as Map?;
    final name = chat ? row['reportedName'] : author?['name'];
    final scheme = Theme.of(context).colorScheme;
    final detail = row['detail'] as String? ?? '';
    final resolution = row['resolution'];
    return Card(margin: const EdgeInsets.only(bottom: 12), child: Padding(
      padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 12, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(_kind(row['targetKind']), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          Text(_reason(row['reason']), style: TextStyle(color: scheme.secondary)),
          Text(_date(row['createdAt']), style: Theme.of(context).textTheme.bodySmall),
        ]),
        const SizedBox(height: 8),
        Text('${_text('Reported by','المبلّغ')}: ${row['reporterName'] ?? '—'}'),
        Text('${chat ? _text('Reported member','العضو المبلغ عنه') : _text('Author','الكاتب')}: ${name ?? '—'}'),
        if (detail.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(_text('Report details','تفاصيل البلاغ'), style: Theme.of(context).textTheme.labelLarge),
          SelectableText(detail),
        ],
        if (!chat) ...[
          const Divider(height: 24),
          if (target == null) Text(_text('Content no longer exists','المحتوى لم يعد موجوداً'))
          else ...[
            SelectableText(target['body'] as String? ?? ''),
            if (target['hiddenAt'] != null) Text(_text('Not public','غير منشور'), style: TextStyle(color: scheme.error)),
            if (target['_count'] is Map) Text('${(target['_count'] as Map)['attachments']} ${_text('attachments','مرفقات')}'),
          ],
        ],
        const SizedBox(height: 12),
        if (_resolved) ...[Text(
          '${resolution == 'HIDE' ? _text('Content hidden','تم إخفاء المحتوى') : resolution == 'DISMISS' ? _text('Dismissed','تم رفض البلاغ') : _text('Resolved','تم إغلاق البلاغ')} · ${_date(row['resolvedAt'])}',
          style: Theme.of(context).textTheme.labelLarge),
          if (row['targetKind']=='LISTING' && resolution=='HIDE' && target!=null) ...[
            if (target['hiddenAt']==null) Text(_text('Currently public','منشور حالياً'),style:TextStyle(color:scheme.secondary)),
            if (target['canRestore']==true && target['revision'] is int) ...[
              const SizedBox(height:12),
              FilledButton.icon(onPressed:_busy || _loading?null:()=>_restoreListing(row,target['revision'] as int),
                icon:const Icon(Icons.restore),label:Text(_text('Restore & publish','استعادة ونشر'))),
            ],
          ],
        ] else Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton(onPressed: _busy || _loading ? null : () => _resolve(row),
            child: Text(chat ? _text('Resolve','إغلاق البلاغ') : _text('Dismiss','رفض البلاغ'))),
          if (!chat) FilledButton(
            style: FilledButton.styleFrom(backgroundColor: scheme.error, foregroundColor: scheme.onError),
            onPressed: _busy || _loading || target == null || target['hiddenAt'] != null ? null : () => _resolve(row, hide: true),
            child: Text(_text('Hide content','إخفاء المحتوى'))),
        ]),
      ])));
  }

  @override
  Widget build(BuildContext context) {
    if (!identical(_viewer, authSession.user)) return const SizedBox.shrink();
    final tabs = [
      ('projects', _text('Project reports','بلاغات المشاريع'), Icons.account_tree_outlined),
      ('community', _text('Community reports','بلاغات المجتمع'), Icons.forum_outlined),
      ('marketplace', _text('Marketplace reports','بلاغات السوق'), Icons.storefront_outlined),
      ('chat', _text('Chat reports','بلاغات المحادثات'), Icons.chat_bubble_outline),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AdminStats(items: [
        for (final (key, title, icon) in tabs)
          AdminStat('${context.tr('Pending')} · $title', _counts[key], icon, onTap: _loading || _busy ? null : () => _change(scope: key, resolved: false)),
      ]),
      const SizedBox(height: 16),
      AdminSection(title: 'Content reports', description: 'Review reported content across the platform.',   children: [
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final (key, title, icon) in tabs) ChoiceChip(
          avatar: Icon(icon, size: 18),
          label: Text(_counts.containsKey(key) ? '$title (${_counts[key]})' : title),
          selected: _scope == key,
          onSelected: _loading || _busy ? null : (_) => _change(scope: key, resolved: false)),
      ]),
      const SizedBox(height: 18),
      ...[
        Row(children: [
          Expanded(child: Wrap(spacing: 8, runSpacing: 6, children: [
            ChoiceChip(label: Text(_text('Pending','معلقة')), selected: !_resolved,
              onSelected: _loading || _busy ? null : (_) => _change(resolved: false)),
            ChoiceChip(label: Text(_text('Resolved','مغلقة')), selected: _resolved,
              onSelected: _loading || _busy ? null : (_) => _change(resolved: true)),
          ])),
          IconButton(tooltip: _text('Refresh reports','تحديث البلاغات'),
            onPressed: _loading || _busy ? null : _load, icon: const Icon(Icons.refresh)),
        ]),
        const SizedBox(height: 10),
        if (_loading || _busy) const LinearProgressIndicator(),
        if (_failed) TextButton(onPressed: _loading || _busy ? null : _load,
          child: Text(_text('Unable to load or update reports. Retry.','تعذر تحميل البلاغات أو تحديثها. حاول مجدداً.'))),
        if (!_loading && !_failed && _rows.isEmpty)
          AdminEmpty(title: _resolved
            ? _text('No resolved reports','لا توجد بلاغات مغلقة') : _text('No pending reports','لا توجد بلاغات معلقة'),
            description: _resolved ? 'Resolved reports will appear here.' : 'New reports awaiting review will appear here.',
            icon: Icons.flag_outlined),
        for (final row in _rows) _report(row),
        if (_page > 1 || _more) Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          IconButton(tooltip: _text('Previous page','الصفحة السابقة'), onPressed: _loading || _busy || _page == 1 ? null : () => _change(page: _page - 1), icon: const Icon(Icons.chevron_left)),
          Text('$_page'),
          IconButton(tooltip: _text('Next page','الصفحة التالية'), onPressed: _loading || _busy || !_more ? null : () => _change(page: _page + 1), icon: const Icon(Icons.chevron_right)),
        ]),
      ],
      ]),
    ]);
  }
}
