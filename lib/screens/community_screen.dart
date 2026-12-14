import 'dart:async';
import '../services/messaging_repository.dart';
import '../services/hardware_projects_repository.dart';
import 'hardware_projects_screen.dart';
import 'components_screen.dart';
import 'public_profile_screen.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/foundation.dart' show Uint8List;
import 'package:file_selector/file_selector.dart';
import '../services/profile_identity_repository.dart';
import '../utils/community_download.dart';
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
  'Add files': 'إرفاق ملفات', 'Share an engineering item': 'مشاركة عنصر هندسي',
  'Project': 'مشروع', 'Component': 'قطعة', 'Listing': 'إعلان بيع',
  'Search': 'بحث', 'Choose item': 'اختر عنصراً', 'Download': 'تنزيل',
  'Remove attachment?': 'إزالة المرفق؟', 'Open image': 'فتح الصورة',
  'Up to 4 files, 5 MiB each': 'حتى ٤ ملفات، ٥ ميبيبايت لكل ملف',
  'Member not found': 'لم يتم العثور على العضو', 'Remove shared item': 'إزالة العنصر المشارك',
  'For you': 'لك', 'Repost': 'إعادة نشر', 'Reposted': 'أعاد النشر',
  'Open original post': 'فتح المنشور الأصلي', 'Send post': 'إرسال المنشور',
  'Post sent': 'تم إرسال المنشور', 'Post reposted': 'تمت إعادة النشر',
  'Community post': 'منشور المجتمع', 'Member posts': 'منشورات العضو',
  'Search recipients': 'البحث عن المستلمين', 'Confirm send': 'تأكيد الإرسال',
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
    this.onOpenProfile, this.repository, this.avatarUrl, this.onOpenReference, this.authorId, this.postId, this.initialQuery = ''});
  final VoidCallback? onFindPeople, onProjects;
  final ValueChanged<String>? onOpenProfile;
  final CommunityRepository? repository;
  final String? avatarUrl;
  final Future<void> Function(String kind, String id)? onOpenReference;
  final String? authorId, postId;
  final String initialQuery;
  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  late final _repo = widget.repository ?? CommunityRepository();
  late final _query = TextEditingController(text: widget.initialQuery);
  final _owner = authSession.user;
  final _posts = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _topics = [], _people = [];
  bool _discoverFailed = false;
  int _discoveryGeneration = 0;
  String _scope = 'all';
  bool get _focused => widget.authorId != null || widget.postId != null;
  String? _type;
  int _page = 1, _generation = 0;
  bool _loading = false, _hasMore = false, _failed = false, _mutating = false;
  bool get _current => mounted && identical(authSession.user, _owner);

  @override
  void initState() { super.initState(); _load(); if (!_focused) { _discover(); } }
  @override
  void dispose() { _query.dispose(); super.dispose(); }

  Future<void> _load({bool more = false}) async {
    if (!_current || (more && (_loading || !_hasMore))) return;
    final generation = ++_generation;
    final page = more ? _page + 1 : 1;
    setState(() { _loading = true; _failed = false; if (!more) { _posts.clear(); _hasMore = false; } });
    try {
      final response = await _repo.feed(scope: _scope, type: _type, query: _query.text.trim(), page: page, authorId: widget.authorId, postId: widget.postId);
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
    if (_focused) {
      openCommunityView(context, query: '#$tag');
      return;
    }
    _query.text = '#$tag';
    setState(() { _scope = 'all'; _type = null; });
    _load();
  }

  Future<void> _mention(String username) async {
    try {
      final members = await const ProfileIdentityRepository().search('@$username');
      if (!mounted || !identical(authSession.user, _owner)) return;
      final match = members.where((m) => m.username.toLowerCase() == username.toLowerCase()).firstOrNull;
      if (match != null) {
        widget.onOpenProfile?.call(match.id);
      } else {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(_tr(context, 'Member not found'))));
      }
    } catch (_) { _error(); }
  }

  Future<void> _openReference(Map<String, dynamic> reference) async {
    try { await widget.onOpenReference?.call(reference['kind'] as String, reference['id'] as String); }
    catch (_) { _error(); }
  }

  Future<void> _removeAttachment(String postId, String id) async {
    if (_mutating || !_current) return;
    final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(_tr(ctx, 'Remove attachment?')), actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_tr(ctx, 'Cancel'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(_tr(ctx, 'Delete'))),
      ]));
    if (!_current || confirm != true || _mutating) return;
    setState(() => _mutating = true);
    try { await _repo.removeAttachment(postId, id); if (_current) await _load(); }
    catch (_) { _error(); }
    finally { if (_current) setState(() => _mutating = false); }
  }

  Future<void> _repost(String id) async {
    if (_mutating || !_current) return;
    setState(() => _mutating = true);
    try {
      await _repo.repost(id);
      if (!mounted || !_current) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(_tr(context, 'Post reposted'))));
      if (!_focused) await _load();
    } catch (_) { _error(); }
    finally { if (_current) setState(() => _mutating = false); }
  }

  Future<void> _sendPost(String id) async {
    final sent = await showDialog<bool>(context: context, builder: (_) => _SendPost(postId: id));
    if (!mounted || !_current || sent != true) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(_tr(context, 'Post sent'))));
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
    final countChanged = await showDialog<bool>(context: context, barrierDismissible: false, builder: (_) =>
      _Comments(repository: _repo, postId: post['id'] as String, viewer: _owner?.id,
        canAccept: post['type'] == 'QUESTION' && post['authorId'] == _owner?.id));
    if (_current && countChanged != false) await _load();
  }

  Widget _post(Map<String, dynamic> post) {
    final theme = Theme.of(context);
    final authorData = Map<String, dynamic>.from(post['author'] as Map);
    final author = ChatParticipant.fromJson(authorData);
    final date = DateTime.tryParse(post['createdAt'] as String)?.toLocal();
    final reactions = List<String>.from(post['myReactions'] as List? ?? []);
    final mine = author.id == _owner?.id;
    final tags = List<String>.from(post['tags'] as List? ?? []);
    final attachments = (post['attachments'] as List? ?? []).map((x) => Map<String, dynamic>.from(x as Map)).toList();
    final reference = post['reference'] as Map<String, dynamic>?;
    final original = post['original'] as Map<String, dynamic>?;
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
            if (original == null) PopupMenuItem(value: 'edit', child: Text(_tr(ctx, 'Edit'))),
            PopupMenuItem(value: 'delete', child: Text(_tr(ctx, 'Delete'))),
          ]),
        ]),
        const SizedBox(height: 12),
        Text(_tr(context, original == null ? (_types[post['type']] ?? 'General post') : 'Reposted'),
          style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.secondary, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        if (post['type'] == 'QUESTION' && post['acceptedCommentId'] != null)
          Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_tr(context, 'Solved'),
            style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.secondary))),
        if ((post['body'] as String).isNotEmpty)
          _LinkedBody(body: post['body'] as String, tags: tags, onTag: _openTag, onMention: _mention),
        if (original != null) ...[
          Card(margin: EdgeInsets.zero, child: ListTile(
            leading: const Icon(Icons.repeat),
            title: Text((original['author'] as Map)['name'] as String),
            subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if ((original['body'] as String).isNotEmpty) Text(original['body'] as String, maxLines: 4, overflow: TextOverflow.ellipsis),
              Text(_tr(context, 'Open original post')),
            ]),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => openCommunityView(context, postId: original['id'] as String))),
        ],
        if (reference != null) ...[
          const SizedBox(height: 10),
          Card(margin: EdgeInsets.zero, child: ListTile(
            leading: Icon(reference['kind'] == 'PROJECT' ? Icons.account_tree_outlined :
              reference['kind'] == 'COMPONENT' ? Icons.memory : Icons.storefront_outlined),
            title: Text(reference['title'] as String),
            subtitle: Text(_tr(context, _referenceKinds[reference['kind']] ?? 'Project')),
            trailing: const Icon(Icons.chevron_right),
            onTap: widget.onOpenReference == null ? null : () => _openReference(reference))),
        ],
        if (attachments.isNotEmpty) ...[
          const SizedBox(height: 12),
          for (final file in attachments) _AttachmentTile(
            key: ValueKey(file['id']), repository: _repo, postId: post['id'] as String, file: file,
            onRemove: mine && (post['body'] as String).isNotEmpty && !_mutating
              ? () => _removeAttachment(post['id'] as String, file['id'] as String) : null),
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
          if (!mine && (original == null || (original['author'] as Map)['id'] != _owner?.id))
            TextButton.icon(onPressed: _mutating ? null : () => _repost(post['id'] as String), icon: const Icon(Icons.repeat, size: 19), label: Text(_tr(context, 'Repost'))),
          TextButton.icon(onPressed: () => _sendPost(post['id'] as String), icon: const Icon(Icons.send_outlined, size: 19), label: Text(_tr(context, 'Send post'))),
        ]),
      ])));
  }

  Widget _side() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    if (widget.onFindPeople != null || widget.onProjects != null) Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(_tr(context, 'Explore the network'), style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      if (widget.onFindPeople != null) TextButton.icon(onPressed: widget.onFindPeople, icon: const Icon(Icons.people_outline), label: Text(_tr(context, 'Find members'))),
      if (widget.onProjects != null) TextButton.icon(onPressed: widget.onProjects, icon: const Icon(Icons.account_tree_outlined), label: Text(_tr(context, 'Explore projects'))),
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
    if (!_focused) ...[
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
      for (final pair in const {'all':'Latest','forYou':'For you','following':'Following','mine':'My posts','saved':'Saved posts'}.entries)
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
    ],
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
        if (!_focused) EngiSectionHeading(title: 'Community', subtitle: 'Connect with engineers, discover their work, and build together.'),
        const SizedBox(height: 24),
        if (_focused) Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 800), child: _feed())) else
        LayoutBuilder(builder: (_, area) => area.maxWidth >= 840
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: _feed()), const SizedBox(width: 20), SizedBox(width: 260, child: _side()),
            ])
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _feed(), const SizedBox(height: 16), _side(),
            ])),
      ])));
}

Future<void> openCommunityView(BuildContext context, {String? authorId, String? postId, String query = ''}) =>
  Navigator.of(context).push<void>(MaterialPageRoute(builder: (routeContext) => Scaffold(
    appBar: AppBar(title: Text(_tr(routeContext, postId != null ? 'Community post' : authorId != null ? 'Member posts' : 'Community'))),
    body: CommunityScreen(authorId: authorId, postId: postId, initialQuery: query,
      onFindPeople: null, onProjects: null,
      onOpenProfile: (id) => Navigator.of(routeContext).push<void>(MaterialPageRoute(builder: (_) => PublicProfileScreen(userId: id))),
      onOpenReference: (kind, id) async {
        if (kind == 'PROJECT') {
          const repository = HardwareProjectsRepository();
          final project = await repository.detail(id);
          if (!routeContext.mounted) return;
          await Navigator.of(routeContext).push<void>(MaterialPageRoute(builder: (_) => HardwareProjectOverview(repository: repository, project: project, mine: false, backLabel: 'Back to post')));
        } else {
          await Navigator.of(routeContext).push<void>(MaterialPageRoute(builder: (_) => Scaffold(
            appBar: AppBar(title: const Text('Marketplace product')), body: ComponentsScreen(initialComponentId: kind == 'LISTING' ? 'listing:$id' : id))));
        }
      }))));

class _SendPost extends StatefulWidget {
  const _SendPost({required this.postId});
  final String postId;
  @override
  State<_SendPost> createState() => _SendPostState();
}
class _SendPostState extends State<_SendPost> {
  final _repo = MessagingRepository();
  final _query = TextEditingController();
  final _key = newClientMessageId();
  List<ChatParticipant> _people = [];
  ChatParticipant? _selected;
  int _version = 0;
  bool _busy = false, _loading = false, _failed = false;
  @override
  void dispose() { _query.dispose(); super.dispose(); }
  Future<void> _search() async {
    if (_busy) return;
    final version = ++_version;
    setState(() { _loading = true; _failed = false; _people = []; _selected = null; });
    try {
      final results = await _repo.searchRecipients(_query.text.trim());
      if (mounted && version == _version) setState(() => _people = results);
    } catch (_) { if (mounted && version == _version) setState(() => _failed = true); }
    finally { if (mounted && version == _version) setState(() => _loading = false); }
  }
  Future<void> _send() async {
    final person = _selected;
    if (person == null || _busy) return;
    setState(() { _busy = true; _failed = false; });
    try {
      final chat = await _repo.open(person.id);
      if (!mounted) return;
      await _repo.sendText(chat.id, clientMessageId: _key, body: communityPostMessage(widget.postId));
      if (mounted) Navigator.pop(context, true);
    } catch (_) { if (mounted) setState(() { _busy = false; _failed = true; }); }
  }
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_tr(context, 'Send post')),
    content: SizedBox(width: 420, height: 310, child: Column(children: [
      TextField(controller: _query, enabled: !_busy, maxLength: 80, onSubmitted: (_) => _search(),
        decoration: InputDecoration(counterText: '', hintText: _tr(context, 'Search recipients'),
          suffixIcon: IconButton(onPressed: _busy ? null : _search, icon: const Icon(Icons.search)))),
      if (_loading) const LinearProgressIndicator(),
      if (_failed) Text(_tr(context, 'Unable to complete this action. Please retry.')),
      Expanded(child: ListView(children: [
        for (final person in _people) ListTile(selected: _selected?.id == person.id,
          leading: ProfileAvatar(name: person.name, url: person.avatarUrl, radius: 18),
          title: Text(person.name), subtitle: Text('@${person.username}'),
          onTap: _busy ? null : () => setState(() => _selected = person)),
      ])),
    ])),
    actions: [
      TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: Text(_tr(context, 'Cancel'))),
      FilledButton(onPressed: _busy || _selected == null ? null : _send, child: Text(_tr(context, 'Confirm send'))),
    ]);
}

const _referenceKinds = {'PROJECT':'Project', 'COMPONENT':'Component', 'LISTING':'Listing'};
const _imageExtensions = ['jpg','jpeg','png','webp'];
const _extensions = [..._imageExtensions,'pdf','txt','md','c','h','cpp','hpp','py','java','ino','v','sv','vhd','vhdl','js','ts','json','csv','sql','dart','kicad_sch','kicad_pcb'];

class _LinkedBody extends StatefulWidget {
  const _LinkedBody({required this.body, required this.tags, required this.onTag, required this.onMention});
  final String body;
  final List<String> tags;
  final ValueChanged<String> onTag, onMention;
  @override
  State<_LinkedBody> createState() => _LinkedBodyState();
}
class _LinkedBodyState extends State<_LinkedBody> {
  final _links = <TapGestureRecognizer>[];
  @override
  void dispose() { for (final link in _links) { link.dispose(); } super.dispose(); }
  @override
  Widget build(BuildContext context) {
    for (final link in _links) { link.dispose(); }
    _links.clear();
    final tags = [...widget.tags]..sort((a,b) => b.length.compareTo(a.length));
    final pattern = RegExp([
      if (tags.isNotEmpty) '#(?:${tags.map(RegExp.escape).join('|')})',
      r'@[a-z0-9][a-z0-9._]{2,39}',
    ].join('|'), caseSensitive: false);
    final spans = <TextSpan>[];
    var cursor = 0;
    for (final match in pattern.allMatches(widget.body)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: widget.body.substring(cursor, match.start)));
      }
      final token = match.group(0)!;
      final link = TapGestureRecognizer()..onTap = () {
        if (token.startsWith('#')) { widget.onTag(token.substring(1).toLowerCase()); }
        else { widget.onMention(token.substring(1)); }
      };
      _links.add(link);
      spans.add(TextSpan(text: token, recognizer: link,
        style: TextStyle(color: Theme.of(context).colorScheme.secondary, fontWeight: FontWeight.w600)));
      cursor = match.end;
    }
    spans.add(TextSpan(text: widget.body.substring(cursor)));
    return SelectableText.rich(TextSpan(style: Theme.of(context).textTheme.bodyLarge, children: spans));
  }
}

class _AttachmentTile extends StatefulWidget {
  const _AttachmentTile({super.key, required this.repository, required this.postId, required this.file, this.onRemove});
  final CommunityRepository repository;
  final String postId;
  final Map<String, dynamic> file;
  final VoidCallback? onRemove;
  @override
  State<_AttachmentTile> createState() => _AttachmentTileState();
}
class _AttachmentTileState extends State<_AttachmentTile> {
  late Future<Uint8List> _image = _fetch();
  bool _busy = false;
  Future<Uint8List> _fetch() => widget.repository.attachment(widget.postId, widget.file['id'] as String);
  Future<void> _download() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _fetch();
      if (!mounted) return;
      await saveCommunityFile(bytes, widget.file['filename'] as String, widget.file['mime'] as String);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(_tr(context, 'Unable to complete this action. Please retry.'))));
      }
    } finally { if (mounted) setState(() => _busy = false); }
  }
  @override
  Widget build(BuildContext context) {
    final name = widget.file['filename'] as String;
    final isImage = widget.file['mime'] == 'image/webp';
    return Padding(padding: const EdgeInsets.only(bottom: 8), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (isImage) FutureBuilder<Uint8List>(future: _image, builder: (ctx, snapshot) {
        if (snapshot.hasError) {
          return TextButton(onPressed: () => setState(() => _image = _fetch()), child: Text(_tr(ctx, 'Unable to load. Retry')));
        }
        final bytes = snapshot.data;
        if (bytes == null) return const SizedBox(height: 100, child: Center(child: CircularProgressIndicator()));
        return InkWell(onTap: () => showDialog<void>(context: context, builder: (ctx) => Dialog(
          child: SizedBox(width: 900, height: MediaQuery.sizeOf(ctx).height * .75, child: Stack(children: [
            Positioned.fill(child: InteractiveViewer(child: Center(child: Image.memory(bytes, fit: BoxFit.contain)))),
            PositionedDirectional(top: 8, end: 8, child: IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close))),
          ])))), child: ClipRRect(borderRadius: BorderRadius.circular(12),
            child: Image.memory(bytes, fit: BoxFit.contain, height: 260, width: double.infinity,
              errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined))));
      }),
      ListTile(dense: true, contentPadding: EdgeInsets.zero,
        leading: Icon(isImage ? Icons.image_outlined : Icons.insert_drive_file_outlined),
        title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text('${((widget.file['size'] as int) / 1024).ceil()} KB'),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(tooltip: _tr(context, 'Download'), onPressed: _busy ? null : _download,
            icon: _busy ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.download_outlined)),
          if (widget.onRemove != null) IconButton(tooltip: _tr(context, 'Delete'), onPressed: widget.onRemove, icon: const Icon(Icons.close)),
        ])),
    ]));
  }
}

class _ReferencePicker extends StatefulWidget {
  const _ReferencePicker({required this.repository});
  final CommunityRepository repository;
  @override
  State<_ReferencePicker> createState() => _ReferencePickerState();
}
class _ReferencePickerState extends State<_ReferencePicker> {
  final _query = TextEditingController();
  String _kind = 'PROJECT';
  bool _loading = false, _failed = false;
  List<Map<String, dynamic>> _items = [];
  int _version = 0;
  @override
  void dispose() { _query.dispose(); super.dispose(); }
  Future<void> _search() async {
    final version = ++_version;
    setState(() { _loading = true; _failed = false; _items = []; });
    try {
      final items = await widget.repository.references(_kind, _query.text.trim());
      if (mounted && version == _version) setState(() => _items = items);
    } catch (_) { if (mounted && version == _version) setState(() => _failed = true); }
    finally { if (mounted && version == _version) setState(() => _loading = false); }
  }
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_tr(context, 'Choose item')),
    content: SizedBox(width: 480, height: 360, child: Column(children: [
      DropdownButtonFormField<String>(initialValue: _kind, isExpanded: true,
        items: _referenceKinds.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(_tr(context, e.value)))).toList(),
        onChanged: (value) { setState(() => _kind = value ?? 'PROJECT'); _search(); }),
      const SizedBox(height: 10),
      TextField(controller: _query, maxLength: 100, onSubmitted: (_) => _search(),
        decoration: InputDecoration(counterText: '', hintText: _tr(context, 'Search'),
          suffixIcon: IconButton(onPressed: _search, icon: const Icon(Icons.search)))),
      if (_loading) const LinearProgressIndicator(),
      if (_failed) TextButton(onPressed: _search, child: Text(_tr(context, 'Unable to load. Retry'))),
      Expanded(child: ListView(children: [
        for (final item in _items) ListTile(title: Text(item['title'] as String),
          trailing: const Icon(Icons.add), onTap: () => Navigator.pop(context, item)),
      ])),
    ])),
    actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(_tr(context, 'Cancel')))]);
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
  bool _busy = false, _failed = false, _picking = false;
  final _files = <({String name, Uint8List bytes})>[];
  late Map<String, dynamic>? _reference = widget.post?['reference'] as Map<String, dynamic>?;
  bool _referenceChanged = false;
  Timer? _mentionTimer;
  int _mentionVersion = 0;
  List<ChatParticipant> _mentions = [];
  String? _mentionPrefix;
  bool get _canSubmit => !_busy && !_picking && (_body.text.trim().isNotEmpty || _files.isNotEmpty);
  @override
  void dispose() { _mentionTimer?.cancel(); _body.dispose(); super.dispose(); }
  void _bodyChanged(String value) {
    _mentionTimer?.cancel();
    final version = ++_mentionVersion;
    final cursor = _body.selection.baseOffset;
    final match = cursor < 0 || cursor > value.length ? null : RegExp(r'(?:^|\\s)@([a-zA-Z0-9._]{1,40}) async {
    if (_busy || _picking || _files.length >= 4) return;
    setState(() { _picking = true; _failed = false; });
    try {
      final files = await openFiles(acceptedTypeGroups: [const XTypeGroup(label: 'Engineering files', extensions: _extensions)]);
      for (final file in files.take(4 - _files.length)) {
        if (await file.length() > 5 * 1024 * 1024) throw const FormatException('File too large');
        final bytes = await file.readAsBytes();
        if (!mounted) return;
        setState(() => _files.add((name: file.name, bytes: bytes)));
      }
    } catch (_) { if (mounted) setState(() => _failed = true); }
    finally { if (mounted) setState(() => _picking = false); }
  }
  Future<void> _choose() async {
    final item = await showDialog<Map<String, dynamic>>(context: context, builder: (_) => _ReferencePicker(repository: widget.repository));
    if (mounted && item != null) setState(() { _reference = item; _referenceChanged = true; });
  }
  Future<void> _submit() async {
    if (!_canSubmit) return;
    setState(() { _busy = true; _failed = false; });
    try {
      await widget.repository.publish(_type, _body.text.trim(), id: widget.post?['id'] as String?,
        referenceKind: _referenceChanged ? (_reference?['kind'] as String? ?? 'NONE') : null,
        referenceId: _referenceChanged ? (_reference?['id'] as String?) : null, files: _files);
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
        onChanged: _bodyChanged, decoration: InputDecoration(hintText: _tr(context, 'Share a question, idea or update…'))),
      for (final person in _mentions) ListTile(dense: true, leading: ProfileAvatar(name: person.name, url: person.avatarUrl, radius: 16), title: Text(person.name), subtitle: Text('@${person.username}'), onTap: _busy ? null : () => _insertMention(person)),
      if (_reference != null) ListTile(
        title: Text(_reference!['title'] as String), subtitle: Text(_tr(context, _referenceKinds[_reference!['kind']] ?? 'Project')),
        trailing: IconButton(tooltip: _tr(context, 'Remove shared item'), onPressed: _busy ? null : () =>
          setState(() { _reference = null; _referenceChanged = true; }), icon: const Icon(Icons.close))),
      for (var i = 0; i < _files.length; i++) ListTile(dense: true,
        leading: _imageExtensions.contains(_files[i].name.split('.').last.toLowerCase())
          ? SizedBox.square(dimension: 48, child: Image.memory(_files[i].bytes, fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined)))
          : const Icon(Icons.insert_drive_file_outlined),
        title: Text(_files[i].name, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: IconButton(onPressed: _busy || _picking ? null : () => setState(() => _files.removeAt(i)), icon: const Icon(Icons.close))),
      Wrap(spacing: 8, children: [
        if (widget.post == null) TextButton.icon(onPressed: _busy || _picking || _files.length >= 4 ? null : _pick,
          icon: const Icon(Icons.attach_file), label: Text(_tr(context, 'Add files'))),
        TextButton.icon(onPressed: _busy ? null : _choose, icon: const Icon(Icons.link), label: Text(_tr(context, 'Share an engineering item'))),
      ]),
      if (widget.post == null) Text(_tr(context, 'Up to 4 files, 5 MiB each'), style: Theme.of(context).textTheme.bodySmall),
      if (_failed) Text(_tr(context, 'Unable to complete this action. Please retry.')),
    ]))),
    actions: [
      TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: Text(_tr(context, 'Cancel'))),
      FilledButton(onPressed: _canSubmit ? _submit : null,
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
).firstMatch(value.substring(0, cursor));
    setState(() { _mentions = []; _mentionPrefix = match?.group(1); });
    final prefix = _mentionPrefix;
    if (prefix == null) return;
    _mentionTimer = Timer(const Duration(milliseconds: 300), () async {
      try {
        final people = await const ProfileIdentityRepository().search('@$prefix');
        if (mounted && version == _mentionVersion) setState(() => _mentions = people.take(5).toList());
      } catch (_) { /* Suggestions are optional. */ }
    });
  }
  void _insertMention(ChatParticipant person) {
    final cursor = _body.selection.baseOffset;
    final prefix = _mentionPrefix;
    if (prefix == null || cursor < prefix.length || cursor > _body.text.length) return;
    final start = cursor - prefix.length;
    if (_body.text.substring(start, cursor) != prefix) return;
    final value = '${person.username} ';
    _body.value = TextEditingValue(text: _body.text.replaceRange(start, cursor, value), selection: TextSelection.collapsed(offset: start + value.length));
    _bodyChanged(_body.text);
  }
  Future<void> _pick() async {
    if (_busy || _picking || _files.length >= 4) return;
    setState(() { _picking = true; _failed = false; });
    try {
      final files = await openFiles(acceptedTypeGroups: [const XTypeGroup(label: 'Engineering files', extensions: _extensions)]);
      for (final file in files.take(4 - _files.length)) {
        if (await file.length() > 5 * 1024 * 1024) throw const FormatException('File too large');
        final bytes = await file.readAsBytes();
        if (!mounted) return;
        setState(() => _files.add((name: file.name, bytes: bytes)));
      }
    } catch (_) { if (mounted) setState(() => _failed = true); }
    finally { if (mounted) setState(() => _picking = false); }
  }
  Future<void> _choose() async {
    final item = await showDialog<Map<String, dynamic>>(context: context, builder: (_) => _ReferencePicker(repository: widget.repository));
    if (mounted && item != null) setState(() { _reference = item; _referenceChanged = true; });
  }
  Future<void> _submit() async {
    if (!_canSubmit) return;
    setState(() { _busy = true; _failed = false; });
    try {
      await widget.repository.publish(_type, _body.text.trim(), id: widget.post?['id'] as String?,
        referenceKind: _referenceChanged ? (_reference?['kind'] as String? ?? 'NONE') : null,
        referenceId: _referenceChanged ? (_reference?['id'] as String?) : null, files: _files);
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
      if (_reference != null) ListTile(
        title: Text(_reference!['title'] as String), subtitle: Text(_tr(context, _referenceKinds[_reference!['kind']] ?? 'Project')),
        trailing: IconButton(tooltip: _tr(context, 'Remove shared item'), onPressed: _busy ? null : () =>
          setState(() { _reference = null; _referenceChanged = true; }), icon: const Icon(Icons.close))),
      for (var i = 0; i < _files.length; i++) ListTile(dense: true,
        leading: _imageExtensions.contains(_files[i].name.split('.').last.toLowerCase())
          ? SizedBox.square(dimension: 48, child: Image.memory(_files[i].bytes, fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined)))
          : const Icon(Icons.insert_drive_file_outlined),
        title: Text(_files[i].name, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: IconButton(onPressed: _busy || _picking ? null : () => setState(() => _files.removeAt(i)), icon: const Icon(Icons.close))),
      Wrap(spacing: 8, children: [
        if (widget.post == null) TextButton.icon(onPressed: _busy || _picking || _files.length >= 4 ? null : _pick,
          icon: const Icon(Icons.attach_file), label: Text(_tr(context, 'Add files'))),
        TextButton.icon(onPressed: _busy ? null : _choose, icon: const Icon(Icons.link), label: Text(_tr(context, 'Share an engineering item'))),
      ]),
      if (widget.post == null) Text(_tr(context, 'Up to 4 files, 5 MiB each'), style: Theme.of(context).textTheme.bodySmall),
      if (_failed) Text(_tr(context, 'Unable to complete this action. Please retry.')),
    ]))),
    actions: [
      TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: Text(_tr(context, 'Cancel'))),
      FilledButton(onPressed: _canSubmit ? _submit : null,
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
