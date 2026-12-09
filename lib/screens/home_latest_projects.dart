import 'package:flutter/material.dart';

import '../design_system/design_tokens.dart';
import '../design_system/widgets/engi_latest_project.dart';
import '../design_system/widgets/engi_recent_products_slider.dart';
import '../design_system/widgets/engi_product_card.dart';
import '../design_system/widgets/project_save_button.dart';
import '../models/hardware_project.dart';
import '../services/favorites_store.dart';
import '../services/hardware_projects_repository.dart';
import '../services/project_favorites_store.dart';
import 'hardware_projects_screen.dart';
import 'public_profile_screen.dart';

/// The published feed is independent of the marketplace request and keeps its
/// last successful snapshot during refreshes.
class HomeLatestProjects extends StatefulWidget {
  const HomeLatestProjects({super.key, required this.onBrowse,
    this.repository = const HardwareProjectsRepository(),
    this.projectFavorites, this.favorites, this.onSavedChanged,
    this.active = true, this.refreshVersion = 0});

  final VoidCallback onBrowse;
  final HardwareProjectsRepository repository;
  final ProjectFavoritesStore? projectFavorites;
  final FavoritesStore? favorites;
  final VoidCallback? onSavedChanged;
  final bool active;
  final int refreshVersion;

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
    final projects = List<HardwareProject>.unmodifiable(page.items.take(12));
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

  Widget _card(HardwareProject project) {
    void open() => Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => HardwareProjectOverview(
        repository: widget.repository, project: project, mine: false,
        favorites: widget.favorites, projectFavorites: widget.projectFavorites,
        onSavedChanged: widget.onSavedChanged)));
    final store = widget.projectFavorites;
    final ownerId = project.ownerId;
    return HardwareProjectCard(
      key: ValueKey(project.id), project: project, repository: widget.repository,
      onTap: open,
      onAuthor: ownerId == null ? null : () => Navigator.of(context).push<void>(
        MaterialPageRoute(builder: (_) => PublicProfileScreen(userId: ownerId))),
      saveControl: store == null ? null : ProjectSaveButton(
        store: store, projectId: project.id, onChanged: widget.onSavedChanged),
    );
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
        TextButton(onPressed: widget.onBrowse, child: const Text('View all projects')),
      ]);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (projects == null || projects.isEmpty) header,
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
          EngiRecentProductsSlider(header: header,
            heightForWidth: (context, width) => EngiProductCard.previewHeight(context, width) + 28,
            cards: [for (final project in projects) _card(project)])
        else if (projects != null && projects.isEmpty && !snapshot.hasError && !loading)
          const Padding(padding: EdgeInsets.only(top: 8), child: EngiEmptyProjects()),
      ]);
    },
  );
}
