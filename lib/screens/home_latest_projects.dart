import 'package:flutter/material.dart';

import '../design_system/design_tokens.dart';
import '../design_system/widgets/engi_latest_project.dart';
import '../design_system/widgets/engi_hover.dart';
import '../design_system/widgets/hardware_project_visuals.dart';
import '../design_system/widgets/project_save_button.dart';
import '../models/hardware_project.dart';
import '../models/profile_identity.dart';
import '../services/favorites_store.dart';
import '../services/hardware_projects_repository.dart';
import '../services/profile_identity_repository.dart';
import '../services/project_favorites_store.dart';
import 'hardware_projects_screen.dart';
import 'public_profile_screen.dart';

/// The featured published project is independent of the marketplace request and keeps its
/// last successful snapshot during refreshes.
class HomeLatestProjects extends StatefulWidget {
  const HomeLatestProjects({super.key, required this.onBrowse,
    this.repository = const HardwareProjectsRepository(),
    this.projectFavorites, this.favorites, this.onSavedChanged,
    this.active = true, this.refreshVersion = 0, this.onOpenProject});

  final VoidCallback onBrowse;
  final HardwareProjectsRepository repository;
  final ProjectFavoritesStore? projectFavorites;
  final FavoritesStore? favorites;
  final VoidCallback? onSavedChanged;
  final bool active;
  final int refreshVersion;
  final ValueChanged<HardwareProject>? onOpenProject;

  @override
  State<HomeLatestProjects> createState() => _HomeLatestProjectsState();
}

class _HomeLatestProjectsState extends State<HomeLatestProjects> {
  late Future<List<HardwareProject>> _future;
  List<HardwareProject>? _cached;
  DateTime? _loadedAt;
  int _request = 0;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant HomeLatestProjects oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshVersion != widget.refreshVersion) _dirty = true;
    final returning = !oldWidget.active && widget.active;
    if (widget.active && (_dirty || (returning &&
        (_loadedAt == null || DateTime.now().difference(_loadedAt!) >= const Duration(minutes: 1))))) {
      _future = _load();
    }
  }

  Future<List<HardwareProject>> _load() async {
    final request = ++_request;
    _dirty = false;
    // Resolve the pinned project through the public, approved endpoint rather
    // than relying on feed order or a database ID specific to one environment.
    const featuredTitle = 'Dual Head Synchronized CNC Machine';
    final projects = <HardwareProject>[];
    var pageNumber = 1;
    while (true) {
      final page = await widget.repository.page(page: pageNumber, query: featuredTitle);
      for (final project in page.items) {
        if (project.title.trim().toLowerCase() == featuredTitle.toLowerCase()) {
          projects.add(project);
          break;
        }
      }
      if (projects.isNotEmpty || !page.hasMore) break;
      pageNumber++;
    }
    if (mounted && request == _request) {
      _cached = projects;
      _loadedAt = DateTime.now();
    }
    return projects;
  }

  void _refresh() {
    final future = _load();
    setState(() {
      _future = future;
    });
  }

  Future<void> _open(HardwareProject project) async {
    final open = widget.onOpenProject;
    if (open != null) {
      open(project);
      return;
    }
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => HardwareProjectOverview(
        repository: widget.repository, project: project, mine: false,
        favorites: widget.favorites, projectFavorites: widget.projectFavorites,
        onSavedChanged: widget.onSavedChanged)));
  }

  Future<void> _openAuthor(String ownerId) async {
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => PublicProfileScreen(userId: ownerId, favorites: widget.favorites,
         projectFavorites: widget.projectFavorites, onSavedChanged: widget.onSavedChanged)));
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<HardwareProject>>(
    future: _future,
    builder: (context, snapshot) {
      final projects = _cached ?? snapshot.data;
      final loading = snapshot.connectionState != ConnectionState.done;
      final header = Row(children: [
        Expanded(child: Text('Featured project',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontFamily: 'EngiSerif', fontFamilyFallback: const ['Georgia', 'serif'],
            fontWeight: FontWeight.w700, color: EngiColors.primary))),
        IconButton(tooltip: 'Refresh featured project',
          onPressed: loading ? null : _refresh, icon: const Icon(Icons.refresh, size: 20)),
        TextButton(onPressed: widget.onBrowse, child: const Row(
          mainAxisSize: MainAxisSize.min, children: [
            Text('View all projects'), SizedBox(width: 8), Icon(Icons.arrow_forward, size: 18),
          ])),
      ]);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        header,
        const SizedBox(height: 8),
        Text('Discover what our engineering community is building.',
          style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 16),
        if (loading && projects == null)
          const Padding(padding: EdgeInsets.symmetric(vertical: 18),
            child: LinearProgressIndicator(minHeight: 2, semanticsLabel: 'Loading featured project')),
        if (snapshot.hasError)
          Padding(padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              const Expanded(child: Text('Could not load featured project.')),
              TextButton(onPressed: _refresh, child: const Text('Retry')),
            ])),
        if (loading && projects != null)
          const LinearProgressIndicator(minHeight: 2),
        if (projects != null && projects.isNotEmpty)
          _ProjectShowcase(
            project: projects.single, repository: widget.repository,
            active: widget.active, store: widget.projectFavorites,
            onSavedChanged: widget.onSavedChanged,
            onOpen: _open, onAuthor: _openAuthor)
        else if (projects != null && projects.isEmpty && !snapshot.hasError && !loading)
          const Padding(padding: EdgeInsets.only(top: 8), child: EngiEmptyProjects()),
      ]);
    },
  );
}

class _ProjectShowcase extends StatefulWidget {
  const _ProjectShowcase({
    required this.project, required this.repository, required this.active,
    required this.onOpen, required this.onAuthor, this.store,
    this.onSavedChanged,
  });

  final HardwareProject project;
  final HardwareProjectsRepository repository;
  final bool active;
  final ProjectFavoritesStore? store;
  final VoidCallback? onSavedChanged;
  final Future<void> Function(HardwareProject) onOpen;
  final Future<void> Function(String) onAuthor;

  @override
  State<_ProjectShowcase> createState() => _ProjectShowcaseState();
}

class _ProjectShowcaseState extends State<_ProjectShowcase> {
  final _authorProfiles = <String, Future<ProfileIdentity?>>{};
  bool _hovered = false, _opening = false;
  bool _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void didUpdateWidget(covariant _ProjectShowcase oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.project.ownerId != widget.project.ownerId) {
      _authorProfiles.clear();
    }
    if (!widget.active) _hovered = false;
  }

  Future<void> _open(Future<void> Function() action) async {
    if (_opening) return;
    _opening = true;
    try {
      await action();
    } finally {
      _opening = false;
    }
  }

  Future<ProfileIdentity?> _loadAuthor(String id) async {
    try {
      return await const ProfileIdentityRepository().view(id);
    } catch (_) {
      return null;
    }
  }

  Widget _avatar(String? ownerId) {
    final fallback = const Icon(Icons.person_outline, color: EngiColors.accentDark, size: 23);
    return ClipOval(
      child: SizedBox(width: 40, height: 40, child: ColoredBox(
        color: EngiColors.accent.withValues(alpha: .14),
        child: FutureBuilder<ProfileIdentity?>(
          future: ownerId == null ? null :
            _authorProfiles.putIfAbsent(ownerId, () => _loadAuthor(ownerId)),
          builder: (context, snapshot) {
            final url = snapshot.data?.avatarUrl;
            if (url == null || url.isEmpty) return fallback;
            return Image.network(url, fit: BoxFit.cover,
              frameBuilder: (context, child, frame, wasSynchronouslyLoaded) =>
                frame != null || wasSynchronouslyLoaded ? child : fallback,
              errorBuilder: (_, _, _) => fallback);
          }),
      )),
    );
  }

  Widget _featuredCard(BuildContext context, double width) {
    final p = widget.project;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final wide = width >= 720;
    final imageUrl = widget.repository.coverUrl(p);
    final padding = wide ? 22.0 : 18.0;
    final titleStyle = (wide ? theme.textTheme.headlineMedium : theme.textTheme.headlineSmall)!
      .copyWith(fontFamily: 'EngiSerif', fontFamilyFallback: const ['Georgia', 'serif'],
        color: scheme.primary, fontWeight: FontWeight.w700, height: 1.15,
        fontSize: wide ? 26 : 23);
    final summaryStyle = theme.textTheme.bodyMedium!.copyWith(height: 1.42);
    final placeholder = Center(child: Column(mainAxisSize: MainAxisSize.min,
      children: [
        Icon(hardwareFieldIcon(p.category.name), size: 48, color: scheme.primary),
        const SizedBox(height: 10),
        const Text('No cover image'),
      ]));
    final image = Semantics(
      label: 'Open project: ${p.title}', button: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Material(
          color: scheme.surfaceContainerHighest,
          child: Stack(fit: StackFit.expand, children: [
            // Keep the complete cover readable. A muted image-backed fill
            // replaces the beige letterbox when aspect ratios differ. Both
            // layers share the same cached NetworkImage; no blur/shader work.
            if (imageUrl != null)
              ExcludeSemantics(child: Image.network(
                imageUrl, fit: BoxFit.cover, opacity: const AlwaysStoppedAnimation(.32),
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              )),
            imageUrl == null ? placeholder : Image.network(
              imageUrl, fit: BoxFit.contain, excludeFromSemantics: true,
              frameBuilder: (context, child, frame, synchronous) =>
                synchronous || frame != null ? child : Center(child: Icon(
                  hardwareFieldIcon(p.category.name), size: 40, color: scheme.outline)),
              errorBuilder: (_, _, _) => placeholder),
            Positioned.fill(child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                key: ValueKey('home-project-cover-${p.id}'),
                onTap: () => _open(() => widget.onOpen(p)),
                hoverColor: EngiColors.accent.withValues(alpha: .12),
              ),
            )),
          ]),
        ),
      ),
    );

    final author = Row(children: [
      _avatar(p.ownerId),
      const SizedBox(width: 9),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(p.ownerName, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
          Text(p.university.isEmpty ? ' ' : p.university,
            maxLines: 1, overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall),
        ])),
      if (p.ownerId != null) Icon(Icons.chevron_right, size: 18, color: scheme.primary),
    ]);
    final info = Padding(
      padding: EdgeInsets.all(padding),
      child: Column(mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(p.category.name.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium?.copyWith(
              color: EngiColors.accentDark, letterSpacing: 1.2, fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Text(hardwareProjectTypeLabel(p.type), maxLines: 1,
            overflow: TextOverflow.ellipsis, style: theme.textTheme.labelMedium),
          const SizedBox(height: 8),
          Text(p.title, style: titleStyle, maxLines: 3,
            overflow: TextOverflow.ellipsis),
          const SizedBox(height: 8),
          Text(p.shortDescription, style: summaryStyle, maxLines: 3,
            overflow: TextOverflow.ellipsis),
          const SizedBox(height: 12),
          if (p.ownerId == null) author else InkWell(
            onTap: () => _open(() => widget.onAuthor(p.ownerId!)),
            borderRadius: BorderRadius.circular(EngiRadius.sm), child: author),
          const SizedBox(height: 12),
          Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: () => _open(() => widget.onOpen(p)),
                style: FilledButton.styleFrom(backgroundColor: EngiColors.accentDark,
                  foregroundColor: Colors.white),
                icon: const Icon(Icons.arrow_forward, size: 18),
                label: const Text('Explore project')),
              if (widget.store != null)
                EngiHover(scale: 1.06, scrollAware: true, child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(shape: BoxShape.circle,
                    color: EngiColors.accent.withValues(alpha: .10),
                    border: Border.all(color: EngiColors.accentDark.withValues(alpha: .45))),
                  child: ProjectSaveButton(store: widget.store!, projectId: p.id,
                    onChanged: widget.onSavedChanged),
                )),
            ]),
        ]),
    );

    return SizedBox(key: ValueKey('home-project-${p.id}'), width: width,
      child: wide ? Stack(children: [
        Positioned(left: 0, top: 0, bottom: 0, width: width * .55, child: image),
        Align(alignment: Alignment.centerRight, child: SizedBox(width: width * .45,
          child: ConstrainedBox(constraints: BoxConstraints(
            minHeight: (width * .55 * 9 / 16).clamp(300.0, double.infinity).toDouble()),
            child: info))),
      ]) : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AspectRatio(aspectRatio: 16 / 9, child: image),
        info,
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final lift = _hovered && widget.active && !_reduced;
    final motionDuration = _reduced ? Duration.zero : const Duration(milliseconds: 180);
    return MouseRegion(
      onEnter: (_) {
        if (_hovered) return;
        setState(() => _hovered = true);
      },
      onExit: (_) {
        if (!_hovered) return;
        setState(() => _hovered = false);
      },
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TweenAnimationBuilder<double>(
            key: const ValueKey('home-project-showcase-hover'),
            tween: Tween<double>(begin: 0, end: lift ? 1 : 0),
            duration: motionDuration,
            curve: Curves.easeOut,
            builder: (context, progress, child) => Transform.translate(
              offset: Offset(0, -4 * progress),
              transformHitTests: false,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(EngiRadius.lg),
                  boxShadow: [BoxShadow(
                    color: scheme.shadow.withValues(alpha: .09 + .10 * progress),
                    blurRadius: 18 + 8 * progress,
                    offset: Offset(0, 5 + 5 * progress))],
                ),
                child: child,
              ),
            ),
            child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: scheme.surface,
              border: Border.all(color: scheme.outlineVariant),
              borderRadius: BorderRadius.circular(EngiRadius.lg)),
            child: LayoutBuilder(builder: (context, area) =>
              _featuredCard(context, area.maxWidth)),
            ),
          ),

      ]),
    );
  }
}
