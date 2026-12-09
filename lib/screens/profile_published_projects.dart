import 'package:flutter/material.dart';
import '../design_system/design_tokens.dart';
import '../design_system/widgets/engi_browse_layout.dart';
import '../models/hardware_project.dart';
import '../services/hardware_projects_repository.dart';
import 'hardware_projects_screen.dart';
import '../services/favorites_store.dart';
import '../services/project_favorites_store.dart';
import '../design_system/widgets/project_save_button.dart';

/// Public portfolio, independently loaded so a project request cannot hide
/// the member identity or the existing marketplace listings.
class ProfilePublishedProjects extends StatefulWidget {
  const ProfilePublishedProjects({super.key, required this.ownerId,
    this.repository = const HardwareProjectsRepository(), this.onOpen,
    this.headerBuilder, this.listings, this.listingCount = 0,
    this.favorites, this.projectFavorites, this.onSavedChanged});
  final String ownerId;
  final HardwareProjectsRepository repository;
  final ValueChanged<HardwareProject>? onOpen;
  final Widget Function(int? projectCount, ValueChanged<int> selectTab)? headerBuilder;
  final FavoritesStore? favorites;
  final ProjectFavoritesStore? projectFavorites;
  final VoidCallback? onSavedChanged;
  final Widget? listings;
  final int listingCount;

  @override
  State<ProfilePublishedProjects> createState() => _ProfilePublishedProjectsState();
}

class _ProfilePublishedProjectsState extends State<ProfilePublishedProjects> {
  List<HardwareProject> _items = [];
  int _page = 0, _request = 0, _tab = 0;
  int? _total;
  bool _loading = true, _more = false, _failed = false, _retryAppend = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ProfilePublishedProjects oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ownerId != widget.ownerId || oldWidget.repository != widget.repository) {
      _items = [];
      _page = 0;
      _tab = 0;
      _total = null;
      _more = false;
      _load();
    }
  }

  Future<void> _load({bool append = false}) async {
    final request = ++_request;
    final owner = widget.ownerId;
    final page = append ? _page + 1 : 1;
    setState(() { _loading = true; _failed = false; _retryAppend = append; });
    try {
      final result = await widget.repository.ownerPublishedPage(owner, page: page);
      if (!mounted || request != _request) return;
      // The public portfolio endpoint includes projects owned by this member
      // and projects where they are an accepted co-author. Its members list
      // contains only accepted, active users; retain the publication guard.
      final items = result.items.where((p) =>
        (p.ownerId == owner || p.members.any((member) => member.id == owner)) &&
        (p.status == null || p.status == 'APPROVED'));
      setState(() {
        _items = {for (final p in [...(append ? _items : <HardwareProject>[]), ...items]) p.id: p}.values.toList();
        _page = page;
        final counts = result.categoryCounts;
        if (counts != null) {
          _total = counts.values.fold<int>(0, (sum, n) => sum + n);
        } else if (!result.hasMore) {
          _total = _items.length;
        } else if (!append) {
          _total = null;
        }
        _more = result.hasMore;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() { _loading = false; _failed = true; });
    }
  }

  void _selectTab(int tab) {
    if (tab == _tab || (tab == 1 && widget.listings == null)) return;
    setState(() => _tab = tab);
  }

  void _open(HardwareProject project) {
    if (widget.onOpen != null) {
      widget.onOpen!(project);
      return;
    }
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) =>
      HardwareProjectOverview(repository: widget.repository, project: project, mine: false,
        favorites: widget.favorites, projectFavorites: widget.projectFavorites,
        backLabel: 'Back to profile', onSavedChanged: widget.onSavedChanged)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final projects = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text(_total == null ? 'Published projects' : 'Published projects ($_total)',
          style: theme.textTheme.headlineSmall?.copyWith(fontFamily: 'EngiSerif',
            fontWeight: FontWeight.w700, color: EngiColors.primary))),
        IconButton(tooltip: 'Refresh published projects',
          onPressed: _loading ? null : () => _load(), icon: const Icon(Icons.refresh)),
      ]),
      Text('Explore the engineering work shared by this member.',
        style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
      const SizedBox(height: 16),
      if (_items.isNotEmpty) LayoutBuilder(builder: (context, area) {
        final width = EngiBrowseMetrics.cardWidth(area.maxWidth);
        final height = EngiBrowseMetrics.cardHeight(context, width);
        return Wrap(spacing: EngiBrowseMetrics.gap, runSpacing: EngiBrowseMetrics.gap,
          children: [for (final project in _items) SizedBox(
            width: width, height: height,
            child: HardwareProjectCard(key: ValueKey(project.id), project: project,
              repository: widget.repository, onTap: () => _open(project),
              saveControl: widget.projectFavorites == null ? null : ProjectSaveButton(
                store: widget.projectFavorites!, projectId: project.id, onChanged: widget.onSavedChanged)),
          )]);
      }),
      if (_loading) const Padding(padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator())),
      if (_failed) Padding(padding: const EdgeInsets.symmetric(vertical: 12),
        child: Center(child: TextButton.icon(
          onPressed: () => _load(append: _retryAppend),
          icon: const Icon(Icons.refresh), label: const Text('Could not load projects. Retry')))),
      if (!_loading && !_failed && _items.isEmpty)
        Container(padding: const EdgeInsets.all(24), decoration: BoxDecoration(
          color: scheme.surface, border: Border.all(color: scheme.outlineVariant),
          borderRadius: BorderRadius.circular(EngiRadius.lg)),
          child: Column(children: [
            const Icon(Icons.folder_open_outlined, color: EngiColors.accentDark, size: 34),
            const SizedBox(height: 8),
            Text('No published projects yet.', style: theme.textTheme.titleSmall),
          ])),
      if (_more && !_loading && !_failed)
        Padding(padding: const EdgeInsets.only(top: 12),
          child: Center(child: OutlinedButton.icon(onPressed: () => _load(append: true),
            icon: const Icon(Icons.expand_more), label: const Text('Load more projects')))),
    ]);
    final listings = widget.listings;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (widget.headerBuilder != null) ...[
        widget.headerBuilder!(_total, _selectTab), const SizedBox(height: 24),
      ],
      if (listings != null) ...[
        EngiBrowseTabs(selectedIndex: _tab, items: [
          EngiBrowseTabItem(_total == null ? 'Projects' : 'Projects ($_total)',
            Icons.folder_outlined, () => _selectTab(0)),
          EngiBrowseTabItem('Listings (${widget.listingCount})', Icons.storefront_outlined,
            () => _selectTab(1)),
        ]),
        const SizedBox(height: 24),
      ],
      if (_tab == 0 || listings == null) projects else listings,
    ]);
  }
}
