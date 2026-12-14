import '../utils/community_counts.dart';
import 'package:flutter/material.dart';
import '../l10n/engi_localization.dart';
import '../models/messaging.dart';
import '../services/auth_session.dart';
import '../services/community_repository.dart';
import '../design_system/widgets/profile_identity_header.dart';
import 'community_screen.dart';
import 'public_profile_screen.dart';

String _label(BuildContext context, String english, String arabic) => context.isArabic ? arabic : english;

/// Independent of the profile and portfolio requests; a feed failure cannot
/// hide the member's existing profile, projects or marketplace listings.
class CommunityProfilePanel extends StatefulWidget {
  const CommunityProfilePanel({super.key, required this.userId, this.session});
  final String userId;
  final AuthSession? session;
  @override
  State<CommunityProfilePanel> createState() => _CommunityProfilePanelState();
}
class _CommunityProfilePanelState extends State<CommunityProfilePanel> {
  AuthSession get _session => widget.session ?? authSession;
  late final _repo = CommunityRepository(session: _session);
  Map<String, dynamic>? _stats;
  List<Map<String,dynamic>> _preview = [];
  bool _previewFailed = false;
  bool _loading = true, _failed = false, _busy = false;
  int _version = 0;
  @override
  void initState() { super.initState(); _load(); }
  @override
  void didUpdateWidget(covariant CommunityProfilePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId) { _stats = null; _preview = []; _load(); }
  }
  Future<void> _load() async {
    final version = ++_version;
    final user = _session.user;
    setState(() { _loading = true; _failed = false; _previewFailed = false; });
    final previewRequest = _loadPreview(version,user);
    try {
      final stats = await _repo.social(widget.userId);
      if (mounted && version == _version && identical(user, _session.user)) setState(() => _stats = stats);
    } catch (_) { if (mounted && version == _version) setState(() => _failed = true); }
    finally { if (mounted && version == _version) setState(() => _loading = false); }
    await previewRequest;
  }
  Future<void> _loadPreview(int version, Object? user) async {
    try {
      final result = await _repo.feed(authorId:widget.userId);
      if (mounted && version == _version && identical(user,_session.user)) {
        setState(() { _preview = communityItems(result).take(3).toList(); _previewFailed = false; });
      }
    } catch (_) {
      if (mounted && version == _version) { setState(() => _previewFailed = true); }
    }
  }
  Future<void> _follow() async {
    if (_busy || _stats == null) return;
    final user = _session.user;
    setState(() => _busy = true);
    try {
      await _repo.follow(widget.userId, _stats!['isFollowing'] != true);
      if (mounted && identical(user, _session.user)) await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(_label(context,'Could not update follow. Retry.','تعذر تحديث المتابعة. حاول مجدداً.'))));
      }
    } finally { if (mounted) setState(() => _busy = false); }
  }
  Future<void> _connections(bool followers) async {
    await showDialog<void>(context: context, builder: (_) => _Connections(repository: _repo, userId: widget.userId, followers: followers));
    if (mounted) await _load();
  }
  Future<void> _posts() async {
    await openCommunityView(context, authorId: widget.userId);
    if (mounted) await _load();
  }
  @override
  Widget build(BuildContext context) {
    final stats = _stats;
    final mine = widget.userId == _session.user?.id;
    return Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(mine ? _label(context,'Community activity','نشاط المجتمع') : _label(context,'Community','المجتمع'), style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        if (_loading) const LinearProgressIndicator(),
        if (_failed) TextButton(onPressed: _load, child: Text(_label(context,'Could not load community stats. Retry','تعذر تحميل إحصاءات المجتمع. حاول مجدداً'))),
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (!mine) OutlinedButton.icon(onPressed: _posts, icon: const Icon(Icons.forum_outlined),
            label: Text('${stats?['posts'] ?? '—'} ${_label(context,'Posts','منشورات')}')),
          OutlinedButton.icon(onPressed: () => _connections(true), icon: const Icon(Icons.people_outline),
            label: Text('${stats?['followers'] ?? '—'} ${_label(context,'Followers','متابعون')}')),
          OutlinedButton.icon(onPressed: () => _connections(false), icon: const Icon(Icons.person_outline),
            label: Text('${stats?['following'] ?? '—'} ${_label(context,'Following','يتابع')}')),
          if (!mine && stats != null) FilledButton.icon(onPressed: _busy || _loading ? null : _follow,
            icon: Icon(stats['isFollowing'] == true ? Icons.person_remove_outlined : Icons.person_add_outlined),
            label: Text(stats['isFollowing'] == true ? _label(context,'Unfollow','إلغاء المتابعة') : _label(context,'Follow','متابعة'))),
        ]),
        if (mine) ...[
          const SizedBox(height: 12),
          ListTile(leading: const Icon(Icons.forum_outlined), title: Text(_label(context,'My posts','منشوراتي')),
            subtitle: Text(_label(context,'Manage your published posts','إدارة منشوراتك')), trailing: const Icon(Icons.chevron_right), onTap: _posts),
          const Divider(height: 1),
          ListTile(leading: const Icon(Icons.favorite_border), title: Text(_label(context,'Liked posts','المنشورات المعجب بها')),
            subtitle: Text(_label(context,'Posts you have liked','المنشورات التي أعجبتك')), trailing: const Icon(Icons.chevron_right),
            onTap: () => openCommunityView(context, likedOnly: true)),
          const Divider(height: 1),
          ListTile(leading: const Icon(Icons.bookmark_outline), title: Text(_label(context,'Saved posts','المنشورات المحفوظة')),
            subtitle: Text(_label(context,'Your private collection','مجموعتك الخاصة')), trailing: const Icon(Icons.chevron_right),
            onTap: () => openCommunityView(context, savedOnly: true)),
        ],
        const SizedBox(height: 12),
        Text(_label(context,'Recent posts','أحدث المنشورات'),style: Theme.of(context).textTheme.titleMedium),
        if (_previewFailed) TextButton(onPressed: _load,child: Text(_label(context,'Retry posts','إعادة تحميل المنشورات'))),
        if (!_loading && !_previewFailed && _preview.isEmpty) Text(_label(context,'No posts yet','لا توجد منشورات بعد')),
        for (final post in _preview) Padding(padding: const EdgeInsets.only(top:8),child: ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10),side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
          leading: const Icon(Icons.forum_outlined),
          title: Text((post['body'] as String? ?? '').trim().isNotEmpty ? post['body'] as String :
            (post['reference'] as Map?)?['title'] as String? ?? _label(context,'Shared post or attachment','منشور مشارك أو مرفق'),maxLines:3,overflow:TextOverflow.ellipsis),
          subtitle: Text('${communityLikeCount(post['reactionCount'] as int? ?? 0,arabic:context.isArabic)} · ${communityCommentCount(post['commentCount'] as int? ?? 0,arabic:context.isArabic)}'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () async { await openCommunityView(context,postId:post['id'] as String); if (mounted) await _load(); },
        )),
        if (_preview.isNotEmpty) TextButton(onPressed:_posts,child:Text(_label(context,'View all posts','عرض جميع المنشورات'))),
      ])));
  }
}
class _Connections extends StatefulWidget {
  const _Connections({required this.repository, required this.userId, required this.followers});
  final CommunityRepository repository;
  final String userId;
  final bool followers;
  @override
  State<_Connections> createState() => _ConnectionsState();
}
class _ConnectionsState extends State<_Connections> {
  final _rows = <ChatParticipant>[];
  bool _loading = false, _failed = false, _more = false;
  int _page = 0;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    if (_loading) return;
    setState(() { _loading = true; _failed = false; });
    try {
      final result = await widget.repository.connections(widget.userId, widget.followers, page: _page + 1);
      if (!mounted) return;
      final people = communityItems(result).map(ChatParticipant.fromJson);
      setState(() {
        final seen = _rows.map((p) => p.id).toSet();
        _rows.addAll(people.where((p) => seen.add(p.id)));
        _page++; _more = result['hasMore'] == true;
      });
    } catch (_) { if (mounted) setState(() => _failed = true); }
    finally { if (mounted) setState(() => _loading = false); }
  }
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.followers ? _label(context,'Followers','متابعون') : _label(context,'Following','يتابع')),
    content: SizedBox(width: 440, height: 370, child: Column(children: [
      if (_loading) const LinearProgressIndicator(),
      if (_failed) TextButton(onPressed: _load, child: Text(_label(context,'Retry','إعادة المحاولة'))),
      Expanded(child: ListView(children: [
        if (!_loading && !_failed && _rows.isEmpty) Text(_label(context,'No members yet','لا يوجد أعضاء بعد')),
        for (final p in _rows) ListTile(leading: ProfileAvatar(name:p.name,url:p.avatarUrl,radius:20),
          title: Text(p.name), subtitle: Text('@${p.username}'),
          onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => PublicProfileScreen(userId:p.id)))),
        if (_more && !_failed) TextButton(onPressed: _loading ? null : _load, child: Text(_label(context,'Load more','عرض المزيد'))),
      ])),
    ])),
    actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(_label(context,'Close','إغلاق')))]);
}
