import 'package:flutter/material.dart';
import '../design_system/design_tokens.dart';
import '../design_system/widgets/engi_page_scroll.dart';
import '../design_system/widgets/engi_section_heading.dart';
import '../design_system/widgets/profile_identity_header.dart';
import '../models/messaging.dart';
import '../services/auth_session.dart';
import '../services/community_repository.dart';
import '../l10n/engi_localization.dart';
import 'messaging_activity_screen.dart';

const _types = <String, String>{
  'GENERAL': 'General post', 'QUESTION': 'Question', 'DISCUSSION': 'Discussion',
  'PROJECT_UPDATE': 'Project update', 'EDUCATIONAL': 'Educational',
  'OPPORTUNITY': 'Opportunity', 'TEAMMATES': 'Looking for teammates',
};
const _arabic = <String, String>{
  'General post': 'منشور عام', 'Question': 'سؤال', 'Discussion': 'نقاش',
  'Project update': 'تحديث مشروع', 'Educational': 'محتوى تعليمي',
  'Opportunity': 'فرصة', 'Looking for teammates': 'البحث عن فريق',
  'Create post': 'إنشاء منشور', 'Edit post': 'تعديل المنشور', 'Delete post?': 'حذف المنشور؟',
  'Share a question, idea or update…': 'شارك سؤالاً أو فكرة أو تحديثاً…',
  'Search posts': 'البحث في المنشورات', 'Latest': 'الأحدث', 'My posts': 'منشوراتي',
  'Saved posts': 'المحفوظات', 'All types': 'جميع الأنواع', 'Post': 'نشر',
  'Comments': 'التعليقات', 'Write a comment…': 'اكتب تعليقاً…', 'Send': 'إرسال',
  'Like': 'إعجاب', 'Helpful': 'مفيد', 'Inspiring': 'ملهم', 'Save': 'حفظ',
  'Load more': 'عرض المزيد', 'No posts found': 'لا توجد منشورات',
  'Unable to load. Retry': 'تعذر التحميل. أعد المحاولة',
  'Unable to complete this action. Please retry.': 'تعذر تنفيذ العملية. أعد المحاولة.',
  'Explore the network': 'استكشف المجتمع', 'Find members': 'البحث عن الأعضاء',
  'Explore projects': 'استكشاف المشاريع', 'Topics': 'المواضيع',
  'Search with #Arduino or another hashtag.': 'ابحث باستخدام وسم مثل #Arduino.',
  'Following': 'أتابعهم', 'Follow': 'متابعة', 'Unfollow': 'إلغاء المتابعة',
  'Trending topics': 'المواضيع الرائجة', 'Suggested people': 'أشخاص مقترحون',
  'No trending topics yet': 'لا توجد مواضيع رائجة بعد', 'No suggestions yet': 'لا توجد اقتراحات بعد',
  'Reply': 'رد', 'Replying to': 'رد على', 'Best answer': 'أفضل إجابة',
  'Mark best answer': 'اختيار أفضل إجابة', 'Remove best answer': 'إلغاء أفضل إجابة',
  'Solved': 'تم الحل', 'Close': 'إغلاق',
  'Delete': 'حذف', 'Edit': 'تعديل', 'Cancel': 'إلغاء', 'No comments yet': 'لا توجد تعليقات بعد',
};
String _tr(BuildContext context, String text) => context.isArabic ? (_arabic[text] ?? context.tr(text)) : text;

class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key, required this.onFindPeople, required this.onProjects,
    this.onOpenProfile, this.repository, this.avatarUrl});
  final VoidCallback onFindPeople, onProjects;
  final ValueChanged<String>? onOpenProfile;
  final CommunityRepository? repository;
  final String? avatarUrl;
  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  late final _repo = widget.repository ?? CommunityRepository();
  final _query = TextEditingController();
  final _owner = authSession.user;
  final _posts = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _topics = [], _people = [];
  bool _discoverFailed = false;
  int _discoveryGeneration = 0;
  String _scope = 'all';
  String? _type;
  int _page = 1, _generation = 0;
  bool _loading = false, _hasMore = false, _failed = false, _mutating = false;
  bool get _current => mounted && identical(authSession.user, _owner);

  @override
  void initState() { super.initState(); _load(); _discover(); }
  @override
  void dispose() { _query.dispose(); super.dispose(); }

  Future<void> _load({bool more = false}) async {
    if (!_current || (more && (_loading || !_hasMore))) return;
    final generation = ++_generation;
    final page = more ? _page + 1 : 1;
    setState(() { _loading = true; _failed = false; if (!more) { _posts.clear(); _hasMore = false; } });
    try {
      final response = await _repo.feed(scope: _scope, type: _type, query: _query.text.trim(), page: page);
      if (!_current || generation != _generation) return;
      final rows = communityItems(response);
      setState(() {
        final ids = _posts.map((p) => p['id']).toSet();
        _posts.addAll(rows.where((p) => ids.add(p['id'])));
        _page = page; _hasMore = response['hasMore'] == true;
      });
    } catch (_) {
      if (_current && generation == _generation) setState(() => _failed = true);
    } finally {
      if (_current && generation == _generation) setState(() => _loading = false);
    }
  }

  Future<void> _discover() async {
    final generation = ++_discoveryGeneration;
    try {
      final response = await _repo.discover();
      if (!_current || generation != _discoveryGeneration) return;
      setState(() {
        _topics = (response['topics'] as List).map((x) => Map<String, dynamic>.from(x as Map)).toList();
        _people = (response['people'] as List).map((x) => Map<String, dynamic>.from(x as Map)).toList();
        _discoverFailed = false;
      });
    } catch (_) {
      if (_current && generation == _discoveryGeneration) {
        setState(() => _discoverFailed = true);
      }
    }
  }

  Future<void> _follow(String id, bool active) async {
    if (_mutating || !_current) return;
    setState(() => _mutating = true);
    try {
      await _repo.follow(id, active);
      if (!_current) return;
      await Future.wait([_load(), _discover()]);
    } catch (_) { _error(); }
    finally { if (_current) setState(() => _mutating = false); }
  }

  void _openTag(String tag) {
    _query.text = '#$tag';
    setState(() { _scope = 'all'; _type = null; });
    _load();
  }

  void _error() {
    if (_current) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(_tr(context, 'Unable to complete this action. Please retry.'))));
    }
  }

  Future<void> _compose([Map<String, dynamic>? post]) async {
    if (_mutating || !_current) return;
    final changed = await showDialog<bool>(context: context, builder: (_) =>
      _Composer(repository: _repo, post: post));
    if (changed == true && _current) {
      if (post == null) { _query.clear(); setState(() { _scope = 'all'; _type = null; }); }
      await Future.wait([_load(), _discover()]);
    }
  }

  Future<void> _delete(String id) async {
    if (_mutating) return;
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(_tr(ctx, 'Delete post?')), actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_tr(ctx, 'Cancel'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(_tr(ctx, 'Delete'))),
      ]));
    if (!_current || confirmed != true || _mutating) return;
    setState(() => _mutating = true);
    try { await _repo.remove(id); if (_current) await Future.wait([_load(), _discover()]); }
    catch (_) { _error(); }
    finally { if (_current) setState(() => _mutating = false); }
  }

  Future<void> _react(Map<String, dynamic> post, String type) async {
    if (_mutating || !_current) return;
    final current = List<String>.from(post['myReactions'] as List? ?? []);
    final active = !current.contains(type);
    setState(() => _mutating = true);
    try {
      await _repo.react(post['id'] as String, type, active);
      if (!_current) return;
      setState(() {
        if (active) { current.add(type); } else { current.remove(type); }
        post['myReactions'] = current;
        if (type != 'SAVE') post['reactionCount'] = (post['reactionCount'] as int) + (active ? 1 : -1);
        if (type == 'SAVE' && !active && _scope == 'saved') _posts.remove(post);
      });
    } catch (_) { _error(); }
    finally { if (_current) setState(() => _mutating = false); }
  }

  Future<void> _comments(Map<String, dynamic> post) async {
    final countChanged = await showDialog<bool>(context: context, builder: (_) =>
      _Comments(repository: _repo, postId: post['id'] as String, viewer: _owner?.id,
        canAccept: post['type'] == 'QUESTION' && post['authorId'] == _owner?.id));
    if (countChanged == true && _current) await _load();
  }

  Widget _post(Map<String, dynamic> post) {
    final theme = Theme.of(context);
    final authorData = Map<String, dynamic>.from(post['author'] as Map);
    final author = ChatParticipant.fromJson(authorData);
    final date = DateTime.tryParse(post['createdAt'] as String)?.toLocal();
    final reactions = List<String>.from(post['myReactions'] as List? ?? []);
    final mine = author.id == _owner?.id;
    final tags = List<String>.from(post['tags'] as List? ?? []);
    Widget action(String label, IconData icon, String type) => TextButton.icon(
      onPressed: _mutating ? null : () => _react(post, type),
      icon: Icon(icon, size: 19, color: reactions.contains(type) ? theme.colorScheme.secondary : null),
      label: Text(_tr(context, label)),
      style: reactions.contains(type) ? TextButton.styleFrom(foregroundColor: theme.colorScheme.secondary) : null);
    return Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          InkWell(onTap: widget.onOpenProfile == null ? null : () => widget.onOpenProfile!(author.id),
            child: ProfileAvatar(name: author.name, url: author.avatarUrl, radius: 23)),
          const SizedBox(width: 12),
          Expanded(child: InkWell(onTap: widget.onOpenProfile == null ? null : () => widget.onOpenProfile!(author.id),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(author.name, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              Text([if (author.username.isNotEmpty) '@${author.username}',
                if ((authorData['major'] as String? ?? '').isNotEmpty) authorData['major'] as String,
                if (date != null) notificationAge(date, DateTime.now(), arabic: context.isArabic)].join(' · '),
                style: theme.textTheme.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
            ]))),
          if (!mine) TextButton(onPressed: _mutating ? null : () => _follow(author.id, post['followingAuthor'] != true),
            child: Text(_tr(context, post['followingAuthor'] == true ? 'Unfollow' : 'Follow'))),
          if (mine) PopupMenuButton<String>(onSelected: (value) {
            if (value == 'edit') { _compose(post); } else { _delete(post['id'] as String); }
          }, itemBuilder: (ctx) => [
            PopupMenuItem(value: 'edit', child: Text(_tr(ctx, 'Edit'))),
            PopupMenuItem(value: 'delete', child: Text(_tr(ctx, 'Delete'))),
          ]),
        ]),
        const SizedBox(height: 12),
        Text(_tr(context, _types[post['type']] ?? 'General post'),
          style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.secondary, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        if (post['type'] == 'QUESTION' && post['acceptedCommentId'] != null)
          Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_tr(context, 'Solved'),
            style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.secondary))),
        SelectableText(post['body'] as String, style: theme.textTheme.bodyLarge),
        if (tags.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 6, children: [for (final tag in tags) ActionChip(label: Text('#$tag'), onPressed: () => _openTag(tag))]),
        ],
        const SizedBox(height: 8),
        Text('${post['reactionCount'] ?? 0} ♡  ·  '
          '${post['commentCount'] ?? 0} ${_tr(context, 'Comments')}', style: theme.textTheme.bodySmall),
        const Divider(),
        Wrap(spacing: 2, children: [
          action('Like', reactions.contains('LIKE') ? Icons.favorite : Icons.favorite_border, 'LIKE'),
          action('Helpful', Icons.thumb_up_outlined, 'HELPFUL'),
          action('Inspiring', Icons.lightbulb_outline, 'INSPIRING'),
          TextButton.icon(onPressed: () => _comments(post), icon: const Icon(Icons.chat_bubble_outline, size: 19),
            label: Text(_tr(context, 'Comments'))),
          action('Save', reactions.contains('SAVE') ? Icons.bookmark : Icons.bookmark_border, 'SAVE'),
        ]),
      ])));
  }

  Widget _side() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(_tr(context, 'Explore the network'), style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      TextButton.icon(onPressed: widget.onFindPeople, icon: const Icon(Icons.people_outline), label: Text(_tr(context, 'Find members'))),
      TextButton.icon(onPressed: widget.onProjects, icon: const Icon(Icons.account_tree_outlined), label: Text(_tr(context, 'Explore projects'))),
    ]))),
    const SizedBox(height: 12),
    Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(_tr(context, 'Trending topics'), style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      if (_topics.isEmpty) Text(_tr(context, 'No trending topics yet')),
      for (final topic in _topics) ListTile(
        dense: true, contentPadding: EdgeInsets.zero, title: Text('#${topic['tag']}'),
        trailing: Text('${topic['count']}'), onTap: () => _openTag(topic['tag'] as String)),
    ]))),
    const SizedBox(height: 12),
    Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(_tr(context, 'Suggested people'), style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      if (_discoverFailed) TextButton(onPressed: _discover, child: Text(_tr(context, 'Unable to load. Retry'))),
      if (!_discoverFailed && _people.isEmpty) Text(_tr(context, 'No suggestions yet')),
      for (final person in _people) Builder(builder: (context) {
        final member = ChatParticipant.fromJson(person);
        return Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(children: [
          InkWell(onTap: widget.onOpenProfile == null ? null : () => widget.onOpenProfile!(member.id),
            child: ProfileAvatar(name: member.name, url: member.avatarUrl, radius: 18)),
          const SizedBox(width: 8),
          Expanded(child: InkWell(onTap: widget.onOpenProfile == null ? null : () => widget.onOpenProfile!(member.id),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(member.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              Text('@${member.username}', maxLines: 1, overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall),
            ]))),
          IconButton(tooltip: _tr(context, 'Follow'), onPressed: _mutating ? null : () => _follow(member.id, true),
            icon: const Icon(Icons.person_add_alt_1_outlined, size: 20)),
        ]));
      }),
    ]))),
  ]);

  Widget _feed() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Card(child: Padding(padding: const EdgeInsets.all(16), child: Row(children: [
      ProfileAvatar(name: _owner?.name ?? 'EngiBridge', url: widget.avatarUrl, radius: 22),
      const SizedBox(width: 12),
      Expanded(child: OutlinedButton(onPressed: () => _compose(), child: Text(_tr(context, 'Share a question, idea or update…')))),
      const SizedBox(width: 8),
      IconButton(tooltip: _tr(context, 'Create post'), onPressed: () => _compose(), icon: const Icon(Icons.edit_square)),
    ]))),
    const SizedBox(height: 14),
    TextField(controller: _query, maxLength: 100, textInputAction: TextInputAction.search,
      onSubmitted: (_) => _load(), decoration: InputDecoration(counterText: '', hintText: _tr(context, 'Search posts'),
        prefixIcon: const Icon(Icons.search), suffixIcon: IconButton(onPressed: () => _load(), icon: const Icon(Icons.arrow_forward)))),
    const SizedBox(height: 10),
    Wrap(spacing: 8, runSpacing: 8, children: [
      for (final pair in const {'all':'Latest','following':'Following','mine':'My posts','saved':'Saved posts'}.entries)
        ChoiceChip(label: Text(_tr(context, pair.value)), selected: _scope == pair.key,
          onSelected: (_) { setState(() => _scope = pair.key); _load(); }),
      PopupMenuButton<String>(tooltip: _tr(context, 'All types'), onSelected: (value) {
        setState(() => _type = value == 'ALL' ? null : value); _load();
      }, itemBuilder: (ctx) => [
        PopupMenuItem(value: 'ALL', child: Text(_tr(ctx, 'All types'))),
        for (final pair in _types.entries) PopupMenuItem(value: pair.key, child: Text(_tr(ctx, pair.value))),
      ], child: Chip(label: Text(_tr(context, _types[_type] ?? 'All types')), avatar: const Icon(Icons.filter_list, size: 18))),
    ]),
    const SizedBox(height: 12),
    if (_loading && _posts.isEmpty) const Center(child: CircularProgressIndicator()),
    if (_failed) TextButton(onPressed: () => _load(), child: Text(_tr(context, 'Unable to load. Retry'))),
    if (!_loading && !_failed && _posts.isEmpty) Card(child: Padding(padding: const EdgeInsets.all(32),
      child: Center(child: Text(_tr(context, 'No posts found'))))),
    for (final post in _posts) Padding(key: ValueKey(post['id']), padding: const EdgeInsets.only(bottom: 12), child: _post(post)),
    if (_hasMore) OutlinedButton(onPressed: _loading ? null : () => _load(more: true), child: Text(_tr(context, 'Load more'))),
  ]);

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, viewport) =>
    EngiPageScroll(maxWidth: 1080, padding: EdgeInsets.all(EngiContent.insetFor(viewport.maxWidth)), child:
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        EngiSectionHeading(title: 'Community', subtitle: 'Connect with engineers, discover their work, and build together.'),
        const SizedBox(height: 24),
        LayoutBuilder(builder: (_, area) => area.maxWidth >= 840
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: _feed()), const SizedBox(width: 20), SizedBox(width: 260, child: _side()),
            ])
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _feed(), const SizedBox(height: 16), _side(),
            ])),
      ])));
}

class _Composer extends StatefulWidget {
  const _Composer({required this.repository, this.post});
  final CommunityRepository repository;
  final Map<String, dynamic>? post;
  @override
  State<_Composer> createState() => _ComposerState();
}
class _ComposerState extends State<_Composer> {
  late final _body = TextEditingController(text: widget.post?['body'] as String? ?? '');
  late String _type = widget.post?['type'] as String? ?? 'GENERAL';
  bool _busy = false, _failed = false;
  @override
  void dispose() { _body.dispose(); super.dispose(); }
  Future<void> _submit() async {
    if (_busy || _body.text.trim().isEmpty) return;
    setState(() { _busy = true; _failed = false; });
    try {
      await widget.repository.publish(_type, _body.text.trim(), id: widget.post?['id'] as String?);
      if (mounted) Navigator.pop(context, true);
    } catch (_) { if (mounted) setState(() { _busy = false; _failed = true; }); }
  }
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_tr(context, widget.post == null ? 'Create post' : 'Edit post')),
    content: SizedBox(width: 540, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      DropdownButtonFormField<String>(initialValue: _type, isExpanded: true,
        items: _types.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(_tr(context, e.value)))).toList(),
        onChanged: _busy ? null : (value) => setState(() => _type = value ?? 'GENERAL')),
      const SizedBox(height: 14),
      TextField(controller: _body, enabled: !_busy, maxLength: 4000, minLines: 5, maxLines: 10,
        onChanged: (_) => setState(() {}), decoration: InputDecoration(hintText: _tr(context, 'Share a question, idea or update…'))),
      if (_failed) Text(_tr(context, 'Unable to complete this action. Please retry.')),
    ]))),
    actions: [
      TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: Text(_tr(context, 'Cancel'))),
      FilledButton(onPressed: _busy || _body.text.trim().isEmpty ? null : _submit,
        child: _busy ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)) :
          Text(_tr(context, widget.post == null ? 'Post' : 'Save'))),
    ]);
}

class _Comments extends StatefulWidget {
  const _Comments({required this.repository, required this.postId, required this.viewer, required this.canAccept});
  final CommunityRepository repository;
  final String postId;
  final String? viewer;
  final bool canAccept;
  @override
  State<_Comments> createState() => _CommentsState();
}
class _CommentsState extends State<_Comments> {
  final _body = TextEditingController();
  final _rows = <Map<String, dynamic>>[];
  bool _loading = false, _busy = false, _changed = false, _failed = false, _more = false;
  int _page = 1;
  String? _replyId, _replyUsername;
  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { _body.dispose(); super.dispose(); }
  Future<void> _load({bool more = false}) async {
    if (_loading) return;
    setState(() { _loading = true; _failed = false; });
    try {
      final page = more ? _page + 1 : 1;
      final result = await widget.repository.comments(widget.postId, page: page);
      if (mounted) {
        setState(() {
          if (!more) _rows.clear();
          _rows.addAll(communityItems(result)); _more = result['hasMore'] == true; _page = page;
        });
      }
    } catch (_) { if (mounted) setState(() => _failed = true); }
    finally { if (mounted) setState(() => _loading = false); }
  }
  Future<void> _mutate({String? id}) async {
    if (_busy || _loading || (id == null && _body.text.trim().isEmpty)) return;
    setState(() { _busy = true; _failed = false; });
    try {
      if (id == null) {
        await widget.repository.comment(widget.postId, _body.text.trim(), parentId: _replyId);
        if (mounted) { _body.clear(); setState(() { _replyId = null; _replyUsername = null; }); }
      }
      else { await widget.repository.deleteComment(id); }
      if (mounted) { _changed = true; await _load(); }
    } catch (_) { if (mounted) setState(() => _failed = true); }
    finally { if (mounted) setState(() => _busy = false); }
  }
  Future<void> _accept(Map<String, dynamic> row) async {
    if (_busy || _loading) return;
    setState(() { _busy = true; _failed = false; });
    try {
      await widget.repository.answer(widget.postId, row['id'] as String, row['accepted'] != true);
      if (mounted) { _changed = true; await _load(); }
    } catch (_) { if (mounted) setState(() => _failed = true); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_tr(context, 'Comments')),
    content: SizedBox(width: 540, height: MediaQuery.sizeOf(context).height * .55,
      child: Column(children: [
        if (_loading) const LinearProgressIndicator(),
        if (_failed) TextButton(onPressed: () => _load(), child: Text(_tr(context, 'Unable to load. Retry'))),
        Expanded(child: ListView(children: [
          if (!_loading && _rows.isEmpty) Text(_tr(context, 'No comments yet')),
          for (final row in _rows) Builder(builder: (context) {
            final author = ChatParticipant.fromJson(Map<String, dynamic>.from(row['author'] as Map));
            return Padding(padding: EdgeInsetsDirectional.only(start: row['parentId'] == null ? 0 : 20, bottom: 8),
              child: ListTile(leading: ProfileAvatar(name: author.name, url: author.avatarUrl, radius: 18),
                title: Text(author.name),
                subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (row['parentUsername'] != null) Text('@${row['parentUsername']}',
                    style: Theme.of(context).textTheme.labelSmall),
                  if (row['accepted'] == true) Text(_tr(context, 'Best answer'),
                    style: TextStyle(color: Theme.of(context).colorScheme.secondary, fontWeight: FontWeight.bold)),
                  SelectableText(row['body'] as String),
                  Wrap(children: [
                    TextButton(onPressed: _busy ? null : () => setState(() { _replyId = row['id'] as String; _replyUsername = author.username; }),
                      child: Text(_tr(context, 'Reply'))),
                    if (widget.canAccept && row['parentId'] == null)
                      TextButton(onPressed: _busy || _loading ? null : () => _accept(row),
                        child: Text(_tr(context, row['accepted'] == true ? 'Remove best answer' : 'Mark best answer'))),
                  ]),
                ]),
                trailing: author.id == widget.viewer ? IconButton(tooltip: _tr(context, 'Delete'),
                  onPressed: _busy ? null : () => _mutate(id: row['id'] as String), icon: const Icon(Icons.delete_outline)) : null));
          }),
          if (_more) TextButton(onPressed: _loading ? null : () => _load(more: true), child: Text(_tr(context, 'Load more'))),
        ])),
        if (_replyId != null) Row(children: [
          Expanded(child: Text('${_tr(context, 'Replying to')} @$_replyUsername')),
          IconButton(onPressed: _busy ? null : () => setState(() { _replyId = null; _replyUsername = null; }), icon: const Icon(Icons.close)),
        ]),
        TextField(controller: _body, enabled: !_busy, maxLength: 2000, maxLines: 3, minLines: 1,
          onChanged: (_) => setState(() {}), decoration: InputDecoration(hintText: _tr(context, 'Write a comment…'))),
      ])),
    actions: [
      TextButton(onPressed: _busy ? null : () => Navigator.pop(context, _changed), child: Text(_tr(context, 'Close'))),
      FilledButton(onPressed: _busy || _loading || _body.text.trim().isEmpty ? null : () => _mutate(), child: Text(_tr(context, 'Send'))),
    ]);
}
