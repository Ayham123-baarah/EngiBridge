import '../../services/social_refresh.dart';
import 'package:flutter/material.dart';
import '../../l10n/engi_localization.dart';
import '../../models/messaging.dart';
import '../../services/auth_session.dart';
import '../../services/hardware_projects_repository.dart';
import 'profile_identity_header.dart';

class ProjectLikeControl extends StatefulWidget {
  const ProjectLikeControl({super.key, required this.repository, required this.projectId, this.onOpenProfile});
  final HardwareProjectsRepository repository;
  final String projectId;
  final ValueChanged<String>? onOpenProfile;
  @override
  State<ProjectLikeControl> createState() => _ProjectLikeControlState();
}

class _ProjectLikeControlState extends State<ProjectLikeControl> {
  final _owner = authSession.user;
  bool _loading = true, _failed = false, _liked = false;
  int _count = 0, _version = 0;
  late final SocialRefresh _live;
  bool get _current => mounted && identical(authSession.user, _owner);

  @override
  void initState() {
    super.initState();
    _load();
    _live = SocialRefresh(canRefresh:()=>_current && TickerMode.valuesOf(context).enabled && !_loading,
      refresh:_refreshSilently);
  }

  @override
  void dispose() { _live.dispose(); super.dispose(); }

  Future<void> _refreshSilently() async {
    final version = _version;
    final data = await widget.repository.likeState(widget.projectId);
    if (_current && !_loading && version==_version) { _apply(data); }
  }

  void _apply(Map<String, dynamic> data) {
    final liked = data['liked'] as bool;
    final count = data['count'] as int;
    setState(() { _liked = liked; _count = count; _failed = false; });
  }

  Future<void> _load() async {
    if (!_current) return;
    _version++;
    setState(() { _loading = true; _failed = false; });
    try {
      final result = await widget.repository.likeState(widget.projectId);
      if (_current) _apply(result);
    } catch (_) {
      if (_current) setState(() => _failed = true);
    } finally {
      if (_current) setState(() => _loading = false);
    }
  }

  Future<void> _toggle() async {
    if (!_current || _loading || _failed) return;
    _version++;
    setState(() => _loading = true);
    try {
      final result = await widget.repository.setLiked(widget.projectId, !_liked);
      if (_current) _apply(result);
    } catch (_) {
      if (mounted && identical(authSession.user, _owner)) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text(context.isArabic ? 'تعذر تحديث الإعجاب. أعد المحاولة.' : 'Could not update like. Please retry.')));
        await _load();
      }
    } finally {
      if (_current) setState(() => _loading = false);
    }
  }

  Future<void> _showLikes() async {
    final id = await showDialog<String>(context: context,
      builder: (_) => _ProjectLikesDialog(repository: widget.repository, projectId: widget.projectId));
    if (_current && id != null) widget.onOpenProfile?.call(id);
  }

  @override
  Widget build(BuildContext context) {
    if (!identical(authSession.user, _owner)) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final label = _liked ? (context.isArabic ? 'إلغاء الإعجاب بالمشروع' : 'Unlike project')
      : (context.isArabic ? 'إعجاب بالمشروع' : 'Like project');
    if (_failed) {
      return IconButton(tooltip: context.tr('Retry'), onPressed: _loading ? null : _load,
        icon: const Icon(Icons.refresh, size: 18));
    }
    return Row(mainAxisSize: MainAxisSize.min, children: [
      IconButton(tooltip: label, onPressed: _loading ? null : _toggle,
        style: IconButton.styleFrom(backgroundColor: scheme.surface,
          minimumSize: const Size(36, 36), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
        icon: Icon(_liked ? Icons.favorite : Icons.favorite_border,
          size: 19, color: _liked ? scheme.secondary : scheme.primary)),
      if (_loading) const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
      else TextButton(
        style: TextButton.styleFrom(minimumSize: const Size(24, 36), padding: const EdgeInsets.symmetric(horizontal: 5)),
        onPressed: _count == 0 ? null : _showLikes,
        child: Text('$_count', semanticsLabel: context.isArabic ? '$_count إعجاب' : '$_count project likes')),
    ]);
  }
}

class _ProjectLikesDialog extends StatefulWidget {
  const _ProjectLikesDialog({required this.repository, required this.projectId});
  final HardwareProjectsRepository repository;
  final String projectId;
  @override
  State<_ProjectLikesDialog> createState() => _ProjectLikesDialogState();
}

class _ProjectLikesDialogState extends State<_ProjectLikesDialog> {
  final _owner = authSession.user;
  final _people = <ChatParticipant>[];
  int _page = 0;
  bool _loading = false, _failed = false, _more = false;
  bool get _current => mounted && identical(authSession.user, _owner);

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (!_current || _loading) return;
    setState(() { _loading = true; _failed = false; });
    try {
      final result = await widget.repository.likes(widget.projectId, page: _page + 1);
      if (!_current) return;
      final rows = projectRows(result['items']).map(ChatParticipant.fromJson).toList();
      setState(() {
        final seen = _people.map((p) => p.id).toSet();
        _people.addAll(rows.where((p) => seen.add(p.id)));
        _page++;
        _more = result['hasMore'] == true;
      });
    } catch (_) {
      if (_current) setState(() => _failed = true);
    } finally {
      if (_current) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Row(children: [
      Expanded(child: Text(context.isArabic ? 'الإعجابات بالمشروع' : 'Project likes')),
      IconButton(tooltip: context.tr('Close'), onPressed: () => Navigator.pop(context),
        icon: const Icon(Icons.close)),
    ]),
    content: SizedBox(width: 400,
      child: !identical(authSession.user, _owner) ? const SizedBox.shrink() : ConstrainedBox(
        constraints: BoxConstraints(maxHeight: (MediaQuery.sizeOf(context).height * .45).clamp(100.0, 340.0).toDouble()),
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (_loading) const LinearProgressIndicator(minHeight: 2),
          if (!_loading && !_failed && _people.isEmpty)
            Padding(padding: const EdgeInsets.all(16), child: Text(context.isArabic ? 'لا توجد إعجابات بعد' : 'No likes yet')),
          for (final p in _people) ListTile(
            leading: ProfileAvatar(name: p.name, url: p.avatarUrl, radius: 20),
            title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: p.username.isEmpty ? null : Text('@${p.username}', maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.pop(context, p.id)),
          if (_failed) TextButton(onPressed: _load, child: const EngiText('Retry')),
          if (_more && !_failed) TextButton(onPressed: _loading ? null : _load, child: const EngiText('Load more')),
      ])))),
  );
}
