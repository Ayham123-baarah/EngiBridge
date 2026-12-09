import 'dart:async';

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

/// The published feed is independent of the marketplace request and keeps its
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
    // The approved endpoint returns a page of 12, newest publication first.
    final page = await widget.repository.page();
    final projects = List<HardwareProject>.unmodifiable(page.items.take(5));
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
        Expanded(child: Text('Latest projects',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontFamily: 'EngiSerif', fontFamilyFallback: const ['Georgia', 'serif'],
            fontWeight: FontWeight.w700, color: EngiColors.primary))),
        IconButton(tooltip: 'Refresh latest projects',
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
            child: LinearProgressIndicator(minHeight: 2, semanticsLabel: 'Loading latest projects')),
        if (snapshot.hasError)
          Padding(padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              const Expanded(child: Text('Could not load latest projects.')),
              TextButton(onPressed: _refresh, child: const Text('Retry')),
            ])),
        if (loading && projects != null)
          const LinearProgressIndicator(minHeight: 2),
        if (projects != null && projects.isNotEmpty)
          _ProjectShowcase(
            projects: projects, repository: widget.repository,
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
    required this.projects, required this.repository, required this.active,
    required this.onOpen, required this.onAuthor, this.store,
    this.onSavedChanged,
  });

  final List<HardwareProject> projects;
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
  int _index = 0;
  int _direction = 1;
  Timer? _timer;
  final _authorProfiles = <String, Future<ProfileIdentity?>>{};
  bool _hovered = false, _focused = false, _paused = false, _opening = false;
  bool _reduced = false, _tickerEnabled = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    _tickerEnabled = TickerMode.valuesOf(context).enabled;
    _syncTimer();
  }

  @override
  void didUpdateWidget(covariant _ProjectShowcase oldWidget) {
    super.didUpdateWidget(oldWidget);
    final previousId = oldWidget.projects[_index].id;
    final found = widget.projects.indexWhere((p) => p.id == previousId);
    _index = found < 0 ? 0 : found;
    if (!identical(oldWidget.projects, widget.projects)) {
      _authorProfiles.clear();
    }
    if (oldWidget.active != widget.active ||
        oldWidget.projects.length != widget.projects.length ||
        !widget.active) {
      if (!widget.active) {
        _hovered = false;
        _focused = false;
      }
      _syncTimer();
    }
  }

  void _syncTimer() {
    _timer?.cancel();
    _timer = null;
    if (!widget.active || !_tickerEnabled || _reduced || _paused ||
        _hovered || _focused || _opening || widget.projects.length < 2) {
      return;
    }
    _timer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!mounted || ModalRoute.of(context)?.isCurrent == false) return;
      _move(1, resetTimer: false);
    });
  }

  void _move(int delta, {bool resetTimer = true}) {
    _select((_index + delta + widget.projects.length) % widget.projects.length,
      delta, resetTimer: resetTimer);
  }

  void _select(int index, int direction, {bool resetTimer = true}) {
    if (index == _index) return;
    setState(() {
      _index = index;
      _direction = direction.sign;
    });
    if (resetTimer) _syncTimer();
  }

  Future<void> _open(Future<void> Function() action) async {
    if (_opening) return;
    _opening = true;
    _syncTimer();
    try {
      await action();
    } finally {
      if (mounted) {
        _opening = false;
        _syncTimer();
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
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

  Widget _slide(BuildContext context, double width) {
    final p = widget.projects[_index];
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final wide = width >= 720;
    final imageUrl = widget.repository.coverUrl(p);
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
            imageUrl == null ? placeholder : Image.network(
              imageUrl, fit: BoxFit.contain, errorBuilder: (_, _, _) => placeholder),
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
          if (p.university.isNotEmpty)
            Text(p.university, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall),
        ])),
      if (p.ownerId != null) Icon(Icons.chevron_right, size: 18, color: scheme.primary),
    ]);
    final info = Padding(
      padding: EdgeInsets.all(wide ? 28 : 20),
      child: Column(mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(p.category.name.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium?.copyWith(
              color: EngiColors.accentDark, letterSpacing: 1.2, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text(hardwareProjectTypeLabel(p.type), style: theme.textTheme.labelMedium),
          const SizedBox(height: 10),
          Text(p.title, maxLines: 3, overflow: TextOverflow.ellipsis,
            style: (wide ? theme.textTheme.headlineMedium : theme.textTheme.headlineSmall)
              ?.copyWith(fontFamily: 'EngiSerif', fontFamilyFallback: const ['Georgia', 'serif'],
                color: scheme.primary, fontWeight: FontWeight.w700, height: 1.18)),
          const SizedBox(height: 12),
          Text(p.shortDescription, maxLines: 3, overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(height: 1.5)),
          const SizedBox(height: 18),
          if (p.ownerId == null) author else InkWell(
            onTap: () => _open(() => widget.onAuthor(p.ownerId!)),
            borderRadius: BorderRadius.circular(EngiRadius.sm), child: author),
          const SizedBox(height: 20),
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
          child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 340),
            child: info))),
      ]) : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AspectRatio(aspectRatio: 16 / 9, child: image),
        info,
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.projects.length;
    final scheme = Theme.of(context).colorScheme;
    final lift = _hovered && widget.active && !_reduced;
    final motionDuration = _reduced ? Duration.zero : const Duration(milliseconds: 180);
    return MouseRegion(
      onEnter: (_) {
        if (_hovered) return;
        setState(() => _hovered = true);
        _syncTimer();
      },
      onExit: (_) {
        if (!_hovered) return;
        setState(() => _hovered = false);
        _syncTimer();
      },
      child: Focus(
        onFocusChange: (value) { _focused = value; _syncTimer(); },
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
            child: LayoutBuilder(builder: (context, area) => ClipRect(
              child: AnimatedSwitcher(
                duration: _reduced ? Duration.zero : const Duration(milliseconds: 450),
                transitionBuilder: (child, animation) => AnimatedBuilder(
                  animation: animation, child: child,
                  builder: (context, content) {
                    final progress = Curves.easeInOut.transform(animation.value);
                    final outgoing = animation.status == AnimationStatus.reverse;
                    return Opacity(opacity: progress,
                      child: FractionalTranslation(
                        translation: Offset(_reduced ? 0 :
                          (outgoing ? 1 : -1) * .16 * _direction * (1 - progress), 0),
                        child: content));
                  }),
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.topCenter,
                  children: [
                    for (final child in previous)
                      IgnorePointer(child: ExcludeSemantics(child: child)),
                    ?current,
                  ]),
                child: _slide(context, area.maxWidth),
              ),
            )),
            ),
          ),
          if (count > 1) ...[
            const SizedBox(height: 8),
            Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
              IconButton(tooltip: 'Previous project', onPressed: () => _move(-1),
                icon: const Icon(Icons.chevron_left)),
              for (var i = 0; i < count; i++)
                Semantics(selected: i == _index, button: true,
                  child: Tooltip(message: 'Show project ${i + 1}', child: InkWell(
                    onTap: () => _select(i, i > _index ? 1 : -1),
                    borderRadius: BorderRadius.circular(20),
                    child: SizedBox(width: 30, height: 44, child: Center(
                      child: AnimatedContainer(
                        duration: _reduced ? Duration.zero : const Duration(milliseconds: 200),
                        width: i == _index ? 22 : 8, height: 8,
                        decoration: BoxDecoration(
                          color: i == _index ? EngiColors.accentDark : scheme.outlineVariant,
                          borderRadius: BorderRadius.circular(10))),
                    )),
                  ))),
              IconButton(tooltip: 'Next project', onPressed: () => _move(1),
                icon: const Icon(Icons.chevron_right)),
              if (!_reduced)
                IconButton(tooltip: _paused ? 'Resume project autoplay' : 'Pause project autoplay',
                  onPressed: () { setState(() { _paused = !_paused; }); _syncTimer(); },
                  icon: Icon(_paused ? Icons.play_arrow : Icons.pause, size: 18)),
            ]),
          ],
        ]),
      ),
    );
  }
}
