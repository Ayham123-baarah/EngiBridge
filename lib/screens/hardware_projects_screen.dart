import '../l10n/engi_localization.dart';
import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../design_system/design_tokens.dart';
import '../design_system/widgets/engi_page_scroll.dart';
import '../design_system/widgets/engi_details_layout.dart';
import '../design_system/widgets/engi_workspace_header.dart';
import '../design_system/widgets/engi_context_search.dart';
import '../design_system/widgets/engi_workspace_modal.dart';
import '../design_system/widgets/engi_browse_layout.dart';
import '../design_system/widgets/engi_back_to_top.dart';
import '../design_system/widgets/hardware_project_visuals.dart';
import '../models/hardware_project.dart';
import '../services/hardware_projects_repository.dart';
import 'publish_hardware_project_screen.dart';
import 'project_overview_sections.dart';
import 'project_team_dialog.dart';
import 'components_screen.dart';
import '../services/favorites_store.dart';
import '../services/project_favorites_store.dart';
import '../design_system/widgets/project_save_button.dart';
import '../design_system/widgets/project_like_control.dart';
import '../services/auth_session.dart';
import 'community_screen.dart';
import 'project_discussion.dart';
import '../services/sound_service.dart';
import 'public_profile_screen.dart';
import '../design_system/widgets/profile_identity_header.dart';

class HardwareProjectsScreen extends StatefulWidget {
  const HardwareProjectsScreen({super.key, this.repository = const HardwareProjectsRepository(),
    this.refreshVersion = 0, this.displayName, this.favorites, this.enableSaved = false, this.active = true,
    this.projectFavorites, this.savedVersion = 0, this.exploreVersion = 0, this.mineVersion = 0, this.onProjectsChanged, this.onPreview, this.embedded = false, this.onProjectSavedChanged, this.headerSearch});
  final HardwareProjectsRepository repository;
  final int refreshVersion;
  final String? displayName;
  final FavoritesStore? favorites;
  final bool enableSaved;
  final bool active;
  final ProjectFavoritesStore? projectFavorites;
  final int savedVersion, exploreVersion, mineVersion;
  final VoidCallback? onProjectsChanged;
  final bool embedded;
  final EngiContextSearch? headerSearch;
  final VoidCallback? onProjectSavedChanged;
  final void Function(HardwareProject project, bool mine)? onPreview;

  @override
  State<HardwareProjectsScreen> createState() => HardwareProjectsScreenState();
}

class HardwareProjectsScreenState extends State<HardwareProjectsScreen> {
  final _search = TextEditingController();
  final _browseScroll = ScrollController();
  final _sidebarScroll = ScrollController();
  bool _showMobileSidebar = false;
  final _recentSearches = <String>[];
  List<HardwareProjectCategory> _categories = [];
  List<HardwareProject> _items = [];
  Map<int, int>? _categoryCounts;
  Timer? _debounce;
  // Exact query keys prevent owner/draft or saved results from leaking into
  // public browsing while a different request is loading.
  final _cache = <(bool, bool, String, int?, String?), ({List<HardwareProject> items,
    Map<int, int>? counts, int page, bool more, DateTime loadedAt})>{};
  (bool, bool, String, int?, String?) get _queryKey =>
      (_mine, _saved, _search.text.trim(), _category, _type);
  bool _hasResults = false;
  bool _failedAppend = false;
  int _request = 0, _page = 1;
  int? _category;
  String? _type;
  String? _status;
  bool get _compact => widget.headerSearch != null;
  List<HardwareProject> get _visibleItems => _mine && _status != null
    ? _items.where((p) => p.status == _status).toList() : _items;
  bool _mine = false, _saved = false, _loading = true, _more = false, _loadingMore = false;
  late final _projectFavorites = widget.projectFavorites ?? ProjectFavoritesStore(widget.repository);
  String? _error, _categoryError;

  @override
  void initState() {
    super.initState();
    _mine = widget.embedded || widget.mineVersion > 0;
    unawaited(_loadCategories());
    unawaited(_load());
    if (widget.enableSaved) unawaited(_projectFavorites.load());
  }

  @override
  void didUpdateWidget(covariant HardwareProjectsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.savedVersion != widget.savedVersion) {
      _savedChanged();
    }
    final exploreRequested = oldWidget.exploreVersion != widget.exploreVersion;
    final mineRequested = oldWidget.mineVersion != widget.mineVersion;
    if (!widget.embedded && (exploreRequested || mineRequested)) {
      _mine = mineRequested; _saved = false; _search.clear(); _category = null; _type = null; _status = null;
      _debounce?.cancel();
      if (_browseScroll.hasClients) _browseScroll.jumpTo(0);
    }
    if (oldWidget.refreshVersion != widget.refreshVersion) {
      _invalidateCache();
      if (widget.active) {
        unawaited(_loadCategories());
        unawaited(_load());
      }
    } else if (mineRequested && !widget.embedded) {
      unawaited(_load());
    } else if (exploreRequested && !widget.embedded) {
      unawaited(_load(useFreshCache: true));
    } else if (!oldWidget.active && widget.active) {
      final cached = _cache[_queryKey];
      if (cached == null || DateTime.now().difference(cached.loadedAt) >= const Duration(minutes: 1)) {
        unawaited(_loadCategories());
        unawaited(_load());
        if (widget.enableSaved) unawaited(_projectFavorites.load());
      }
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _browseScroll.dispose();
    _sidebarScroll.dispose();
    if (widget.projectFavorites == null) _projectFavorites.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    try {
      final rows = await widget.repository.categories();
      if (!mounted) return;
      setState(() { _categories = rows; _categoryError = null; });
    } catch (_) {
      if (mounted) setState(() => _categoryError = 'Categories unavailable.');
    }
  }

  void _invalidateCache({String? removedId}) {
    final key = _queryKey;
    final current = _cache[key];
    _cache.clear();
    // Keep only the exact currently displayed query as a temporary snapshot.
    // Other tabs must fetch again after moderation or project mutations.
    if (current != null) {
      _cache[key] = (items: removedId == null ? current.items
          : current.items.where((p) => p.id != removedId).toList(),
        counts: current.counts, page: current.page, more: current.more,
        loadedAt: DateTime.fromMillisecondsSinceEpoch(0));
    }
  }

  Future<void> _load({bool append = false, bool useFreshCache = false}) async {
    _debounce?.cancel();
    final request = ++_request;
    final key = _queryKey;
    final cached = _cache[key];
    final fresh = !append && useFreshCache && cached != null &&
        DateTime.now().difference(cached.loadedAt) < const Duration(minutes: 1);
    final page = append ? _page + 1 : 1;
    setState(() {
      _error = null;
      _failedAppend = false;
      _loadingMore = append;
      _loading = !append && !fresh;
      if (!append) {
        _items = cached?.items ?? [];
        _hasResults = cached != null;
        _more = cached?.more ?? false;
        _page = cached?.page ?? 1;
        _categoryCounts = cached?.counts;
      }
    });
    if (fresh) return;
    try {
      final data = _saved
        ? await widget.repository.savedPage(page: page, query: _search.text, categoryId: _category, type: _type)
        : await widget.repository.page(mine: _mine, page: page,
          query: _search.text, categoryId: _category, type: _type);
      if (!mounted || request != _request) return;
      setState(() {
        _items = append ? [..._items, ...data.items.where((p) => !_items.any((old) => old.id == p.id))] : data.items;
        if (!append) _categoryCounts = data.categoryCounts;
        _page = page; _more = data.hasMore; _loading = false; _loadingMore = false;
        _hasResults = true;
        _cache.remove(key);
        _cache[key] = (items: _items, counts: _categoryCounts, page: _page,
          more: _more, loadedAt: DateTime.now());
        if (_cache.length > 12) _cache.remove(_cache.keys.first);
      });
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() { _error = 'Could not load projects. Please try again.'; _loading = false; _loadingMore = false; _failedAppend = append; });
    }
  }

  void _changeTab(bool mine) {
    if (_mine == mine && !_saved) return;
    if (_browseScroll.hasClients) _browseScroll.jumpTo(0);
    setState(() { _mine = mine; _saved = false; _search.clear(); _category = null; _type = null; _status = null; });
    unawaited(_load(useFreshCache: true));
  }

  void _showSaved() {
    if (_saved) return;
    if (_browseScroll.hasClients) _browseScroll.jumpTo(0);
    setState(() { _mine = false; _saved = true; _search.clear(); _category = null; _type = null; _status = null; });
    unawaited(_projectFavorites.load());
    unawaited(_load(useFreshCache: true));
  }

  void _savedChanged() {
    if (!mounted) return;
    final key = _queryKey;
    final current = _saved ? _cache[key] : null;
    _cache.removeWhere((key, _) => key.$2);
    if (_saved && widget.active) {
      if (current != null && _projectFavorites.ready) {
        _cache[key] = (items: current.items.where((p) => _projectFavorites.contains(p.id)).toList(),
          counts: current.counts, page: current.page, more: current.more,
          loadedAt: DateTime.fromMillisecondsSinceEpoch(0));
      }
      unawaited(_load());
    }
  }

  void _notifySavedChanged() {
    _savedChanged();
    widget.onProjectSavedChanged?.call();
  }

  Widget? _saveControl(HardwareProject project) {
    if (!widget.enableSaved || (project.status != null && project.status != 'APPROVED')) return null;
    return ProjectSaveButton(store: _projectFavorites, projectId: project.id, onChanged: _notifySavedChanged);
  }

  void _searchChanged(String value) {
    _debounce?.cancel();
    ++_request;
    setState(() { _loading = true; _loadingMore = false; _more = false; _error = null;
      _items = []; _hasResults = false; _categoryCounts = null; });
    _debounce = Timer(const Duration(milliseconds: 350), () => unawaited(_load(useFreshCache: true)));
  }

  Future<void> _create() async {
    if (_categories.isEmpty) {
      await _loadCategories();
      if (!mounted || _categories.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: EngiText('Hardware categories unavailable. Please retry.')));
        }
        return;
      }
    }
    final created = await showEngiWorkspaceModal<bool>(context, title: 'Publish a project', maxWidth: 1180, maxHeight: 900,
      builder: (_) => PublishHardwareProjectScreen(modal: true, repository: widget.repository, categories: _categories));
    if (!mounted || created != true) return;
    widget.onProjectsChanged?.call();
    _invalidateCache();
    await _load();
  }

  final _managing = <String>{};

  Future<void> _editProject(HardwareProject project) async {
    if (!_mine || !project.canManage || !_managing.add(project.id)) return;
    setState(() {});
    try {
      if (project.status == 'APPROVED' || project.status == 'PENDING') {
        final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
          title: const EngiText('Edit project?'),
          content: Text(project.status == 'APPROVED'
            ? 'Saving changes will temporarily unpublish this project. Submit it for review again to make it public.'
            : 'Saving changes will return this project to a draft. Submit it again when you are ready.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const EngiText('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const EngiText('Edit project')),
          ],
        ));
        if (confirmed != true || !mounted) return;
      }
      if (_categories.isEmpty) await _loadCategories();
      if (!mounted) return;
      if (_categories.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: EngiText('Hardware categories unavailable. Please retry.')));
        return;
      }
      await showEngiWorkspaceModal<bool>(context, title: 'Edit project', maxWidth: 1180, maxHeight: 900,
        builder: (_) => PublishHardwareProjectScreen(modal: true, repository: widget.repository, categories: _categories, initial: project));
      if (mounted) {
        widget.onProjectsChanged?.call();
        _invalidateCache();
        await _load();
        if (widget.enableSaved) unawaited(_projectFavorites.load());
      }
    } finally {
      if (mounted) setState(() => _managing.remove(project.id));
    }
  }

  Future<void> _archiveProject(HardwareProject project) async {
    final revision = project.revision;
    if (!_mine || !project.canManage || revision == null || !_managing.add(project.id)) return;
    setState(() {});
    try {
      final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
        title: const EngiText('Remove project?'),
        content: Text('Remove "${project.title}" from My projects and public discovery? '
          'It will no longer be accessible to other users. This cannot be undone in the app.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const EngiText('Cancel')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error,
            foregroundColor: Theme.of(context).colorScheme.onError),
            onPressed: () => Navigator.pop(context, true), child: const EngiText('Remove project')),
        ],
      ));
      if (confirmed != true || !mounted) return;
      await widget.repository.mutate(project.id, '/archive', revision);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: EngiText('Project removed.')));
      widget.onProjectsChanged?.call();
      _invalidateCache(removedId: project.id);
      await _load();
      if (widget.enableSaved) unawaited(_projectFavorites.load());
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: EngiText('Could not remove project. Refresh and try again.')));
      await _load();
    } finally {
      if (mounted) setState(() => _managing.remove(project.id));
    }
  }

  Future<void> _manageTeam(HardwareProject project) async {
    final changed = await showProjectTeamDialog(context, widget.repository, project.id);
    if (!mounted || changed != true) return;
    widget.onProjectsChanged?.call();
    _invalidateCache();
    await _load();
  }

  Future<void> _openInvitations() async {
    final changed = await showProjectInvitationsDialog(context, widget.repository);
    if (!mounted || changed != true) return;
    widget.onProjectsChanged?.call();
    _invalidateCache();
    await _load();
  }

  Widget? _manageControl(HardwareProject project) {
    if (!_mine || !project.canManage || project.revision == null) return null;
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(width: 36, height: 36, child: Material(
      color: scheme.surface,
      shape: const CircleBorder(),
      child: PopupMenuButton<String>(
        padding: EdgeInsets.zero, iconSize: 18,
        tooltip: 'Manage project',
        enabled: !_managing.contains(project.id),
        icon: const Icon(Icons.more_horiz),
        onSelected: (action) {
          if (action == 'preview') {
            unawaited(_previewProject(project));
          } else if (action == 'edit') {
            unawaited(_editProject(project));
          } else if (action == 'team') {
            unawaited(_manageTeam(project));
          } else if (action == 'archive') {
            unawaited(_archiveProject(project));
          }
        },
        itemBuilder: (_) => [
          if (project.status == 'DRAFT' || project.status == 'REJECTED')
            const PopupMenuItem(value: 'preview', child: EngiText('Preview project')),
          PopupMenuItem(value: 'edit', child: Text(project.status == 'DRAFT'
            ? 'Continue editing' : 'Edit project')),
          const PopupMenuItem(value: 'team', child: EngiText('Manage team')),
          const PopupMenuDivider(),
          PopupMenuItem(value: 'archive', child: EngiText('Remove project',
            style: TextStyle(color: scheme.error))),
        ],
      ),
    ));
  }

  Future<void> _open(HardwareProject project) async {
    if (_mine && project.canManage && (project.status == 'DRAFT' || project.status == 'REJECTED')) {
      await _editProject(project);
      return;
    }
    await _previewProject(project);
  }

  Future<void> _previewProject(HardwareProject project) async {
    final preview = widget.onPreview;
    if (preview != null) {
      preview(project, _mine && project.canManage);
      return;
    }
    await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) =>
      HardwareProjectOverview(repository: widget.repository, project: project, mine: _mine && project.canManage,
        favorites: widget.favorites,
        projectFavorites: widget.enableSaved ? _projectFavorites : null, onSavedChanged: _notifySavedChanged)));
  }

  void _resetFilters() {
    setState(() { _category = null; _type = null; _status = null; _search.clear(); });
    unawaited(_load());
  }

  void _submitSearch(String value) {
    final query = value.trim();
    if (query.isNotEmpty) {
      setState(() {
        _recentSearches.remove(query);
        _recentSearches.insert(0, query);
        if (_recentSearches.length > 8) _recentSearches.removeLast();
      });
    }
    FocusScope.of(context).unfocus();
    unawaited(_load());
  }

  Widget _typeFilter() => EngiBrowseSelect<String>(
    label: 'Project type', value: _type ?? 'ALL',
    items: [
      for (final type in ['ALL', 'GRADUATION', 'COURSE', 'PERSONAL'])
        DropdownMenuItem(value: type, child: Text(
          type == 'ALL' ? 'All project types' : hardwareProjectTypeLabel(type),
          overflow: TextOverflow.ellipsis)),
    ],
    onChanged: (value) {
      if (value == null) return;
      setState(() => _type = value == 'ALL' ? null : value);
      unawaited(_load());
    },
  );

  bool get _filtered => _category != null || _type != null || _search.text.trim().isNotEmpty || (_mine && _status != null);

  Widget _categoriesPanel({required bool vertical}) {
    final entries = <HardwareProjectCategory?>[null,
      for (final category in _categories)
        if (!_compact || (!_mine && !_saved) || _categoryCounts == null ||
          category.id == _category || (_categoryCounts![category.id] ?? 0) > 0) category];
    Widget tile(HardwareProjectCategory? category) => EngiBrowseCategoryTile(
      compact: _compact, label: category?.name ?? 'All fields', icon: hardwareFieldIcon(category?.name),
      selected: _category == category?.id,
      count: _categoryCounts == null ? null : category == null
        ? _categoryCounts!.values.fold<int>(0, (sum, count) => sum + count)
        : _categoryCounts![category.id] ?? 0,
      onTap: () { setState(() => _category = category?.id); unawaited(_load()); },
    );
    if (vertical) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final entry in entries) tile(entry),
      ]);
    }
    return SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
      for (final entry in entries) Padding(padding: const EdgeInsetsDirectional.only(end: 8),
        child: SizedBox(width: 150, height: 48, child: tile(entry))),
    ]));
  }

  Widget _filters({required bool vertical}) => EngiBrowseSidebar(
    quiet: _compact, title: 'Engineering fields', children: [
      _categoriesPanel(vertical: vertical),
      if (_categoryError != null)
        TextButton.icon(onPressed: _loadCategories, icon: const Icon(Icons.refresh), label: Text(_categoryError!)),
    ],
  );

  Widget _results() {
    if (_loading && !_hasResults) {
      return const _ProjectLoadingGrid();
    }
    if (_items.isEmpty && _error == null) {
      final filtered = _category != null || _type != null || _search.text.trim().isNotEmpty;
      if (_saved) {
        return Card(child: Padding(padding: const EdgeInsets.all(32), child: Center(child: Column(
          mainAxisSize: MainAxisSize.min, children: [
            Container(width: 64, height: 64, decoration: BoxDecoration(color: EngiColors.accent.withValues(alpha: .12), shape: BoxShape.circle),
              child: Icon(Icons.bookmark_border, size: 32, color: Theme.of(context).colorScheme.secondary)),
            const SizedBox(height: 14),
            EngiText(filtered ? 'No matching saved projects.' : 'No saved projects yet.', style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            EngiText(filtered ? 'Try another search or clear the filters.' : 'Discover engineering projects and save your inspiration for later.', textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(style: FilledButton.styleFrom(backgroundColor: EngiColors.accent, foregroundColor: EngiColors.accentInk),
              onPressed: filtered ? _resetFilters : () => _changeTab(false),
              child: EngiText(filtered ? 'Reset filters' : 'Explore projects')),
          ]))));
      }
      return HardwareProjectsEmpty(
        mine: _mine, filtered: filtered, onCreate: _create, onReset: _resetFilters);
    }
    final visible = _visibleItems;
    return Column(children: [
      if (visible.isEmpty && _items.isNotEmpty && _error == null)
        Padding(padding: const EdgeInsets.all(24), child: Text(_more
          ? 'No matching projects loaded yet. Load more to continue.' : 'No projects in this status.')),
      if (visible.isNotEmpty)
        LayoutBuilder(builder: (context, area) {
          final columns = EngiBrowseMetrics.columns(area.maxWidth);
          return GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
            primary: false, clipBehavior: Clip.none, itemCount: visible.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: columns,
              crossAxisSpacing: EngiBrowseMetrics.gap, mainAxisSpacing: EngiBrowseMetrics.gap,
              mainAxisExtent: EngiBrowseMetrics.cardHeight(context, EngiBrowseMetrics.cardWidth(area.maxWidth))),
            itemBuilder: (context, index) {
              final project = visible[index];
              return HardwareProjectCard(key: ValueKey(project.id),
                project: project, repository: widget.repository, onTap: () => _open(project),
                onAuthor: project.ownerId == null ? null : () => Navigator.of(context).push<void>(
                  MaterialPageRoute(builder: (_) => PublicProfileScreen(userId: project.ownerId!, favorites: widget.favorites,
                     projectFavorites: widget.enableSaved ? _projectFavorites : null, onSavedChanged: _notifySavedChanged))),
                saveControl: _mine ? _manageControl(project) : _saveControl(project));
            });
        }),
      if (_error != null) Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Center(child:
        Column(children: [Text(_error!, textAlign: TextAlign.center),
          TextButton.icon(onPressed: () => unawaited(_load(append: _failedAppend)),
            icon: const Icon(Icons.refresh), label: const EngiText('Retry'))]))),
      if (_more && _error == null && !_loading) Padding(padding: const EdgeInsets.only(top: 20), child: Center(
        child: OutlinedButton(onPressed: _loadingMore ? null : () => unawaited(_load(append: true)),
          child: EngiText(_loadingMore ? 'Loading…' : 'Load more')))),
    ]);
  }

  Widget _statusSummary() {
    final entries = <(String?, String, Color)>[
      (null, 'All projects', Theme.of(context).colorScheme.primary),
      ('APPROVED', 'Published', Theme.of(context).colorScheme.secondary),
      ('DRAFT', 'Draft', Theme.of(context).colorScheme.onSurfaceVariant),
      ('PENDING', 'Pending', const Color(0xFF825510)),
      ('REJECTED', 'Rejected', Theme.of(context).colorScheme.error),
    ];
    return LayoutBuilder(builder: (context, area) {
      final cols = area.maxWidth >= 680 ? 5 : area.maxWidth >= 360 ? 3 : 2;
      final width = (area.maxWidth - (cols - 1) * 8) / cols;
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final entry in entries) SizedBox(width: width, child: Semantics(
            selected: _status == entry.$1, button: true, child: Material(
              color: _status == entry.$1 ? EngiColors.accent.withValues(alpha: .12) : Theme.of(context).colorScheme.surfaceContainerLow,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: _status == entry.$1 ? Theme.of(context).colorScheme.secondary : Theme.of(context).colorScheme.outlineVariant)),
              child: InkWell(key: ValueKey('project-status-${entry.$1 ?? 'all'}'),
                borderRadius: BorderRadius.circular(10), onTap: () => setState(() => _status = entry.$1),
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8), child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${entry.$1 == null ? _items.length : _items.where((p) => p.status == entry.$1).length}',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(color: entry.$3, fontWeight: FontWeight.w700)),
                    EngiText(entry.$2, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(color: entry.$3)),
                  ])),
              ),
            ),
          )),
        ]),
        if (_more) const Padding(padding: EdgeInsets.only(top: 5), child: EngiText('Counts reflect loaded projects.')),
      ]);
    });
  }

  Widget _gallery({required bool wide}) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    if (!wide) ...[
      OutlinedButton.icon(
        onPressed: () => setState(() => _showMobileSidebar = !_showMobileSidebar),
        icon: const Icon(Icons.tune),
        label: EngiText(_showMobileSidebar ? 'Hide categories & filters' : 'Categories & filters')),
      if (_showMobileSidebar) ...[
        const SizedBox(height: 8), _filters(vertical: true),
      ],
      const SizedBox(height: 12),
    ],
    Padding(padding: const EdgeInsets.only(top: 6), child: Wrap(
      alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12, runSpacing: 8, children: [
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (!widget.embedded) EngiText(_saved ? 'Saved projects' : _mine ? 'Your projects' : 'Discover projects',
            style: (_compact ? Theme.of(context).textTheme.titleMedium : Theme.of(context).textTheme.titleLarge)?.copyWith(
              fontFamily: 'EngiSerif', fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.primary)),
          if (_hasResults && _error == null)
            Text(context.isArabic ? 'عدد المشاريع: ${_visibleItems.length}${_more ? ' · المزيد متاح' : ''}' : '${_visibleItems.length} ${_visibleItems.length == 1 ? 'project' : 'projects'} shown${_more ? ' · more available' : ''}',
              style: Theme.of(context).textTheme.bodySmall),
        ]),
        if (_compact) Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          if (_mine) TextButton.icon(onPressed: _openInvitations, icon: const Icon(Icons.group_outlined, size: 18), label: const EngiText('Invitations')),
          PopupMenuButton<String>(tooltip: 'Project type and refresh',
            onSelected: (value) {
              if (value == 'REFRESH') {
                if (widget.enableSaved) unawaited(_projectFavorites.load());
              } else { setState(() => _type = value == 'ALL' ? null : value); }
              unawaited(_load());
            }, itemBuilder: (_) => [
              for (final type in ['ALL', 'GRADUATION', 'COURSE', 'PERSONAL'])
                CheckedPopupMenuItem(value: type, checked: (_type ?? 'ALL') == type,
                  child: EngiText(type == 'ALL' ? 'All project types' : hardwareProjectTypeLabel(type))),
              const PopupMenuDivider(),
              PopupMenuItem(value: 'REFRESH', enabled: !_loading, child: const EngiText('Refresh projects')),
            ], child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10), child: Row(mainAxisSize: MainAxisSize.min, children: [
              EngiText(_type == null ? 'All project types' : hardwareProjectTypeLabel(_type!)), const SizedBox(width: 4), const Icon(Icons.expand_more, size: 18),
            ]))),
        ]) else Row(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(width: 176, child: _typeFilter()),
          const SizedBox(width: 4),
          IconButton(onPressed: _loading ? null : () {
            if (widget.enableSaved) unawaited(_projectFavorites.load());
            unawaited(_load());
          }, tooltip: 'Refresh projects', icon: const Icon(Icons.refresh)),
        ]),
      ])),
    if (_mine && !_compact) Align(alignment: Alignment.centerLeft, child: TextButton.icon(
      onPressed: _openInvitations, icon: const Icon(Icons.group_outlined), label: const EngiText('Project invitations'))),
    if (_compact && _mine && _hasResults) ...[const SizedBox(height: 10), _statusSummary()],
    if (_filtered) Align(alignment: Alignment.centerLeft,
      child: TextButton(onPressed: _resetFilters, child: const EngiText('Reset filters'))),
    const SizedBox(height: 12),
    if (_loading && _hasResults)
      const Padding(padding: EdgeInsets.only(bottom: 8), child: LinearProgressIndicator(minHeight: 2)),
    TweenAnimationBuilder<double>(
      key: ValueKey((_mine, _saved)),
      tween: Tween(begin: MediaQuery.disableAnimationsOf(context) ? 1.0 : .82, end: 1.0),
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      builder: (_, value, child) => Opacity(opacity: value, child: child),
      child: _results(),
    ),
  ]);

  Widget _embeddedContent() => EngiPageScroll(
    maxWidth: 1180, showBackToTop: true,
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LayoutBuilder(builder: (context, area) {
        final title = EngiText('My projects', style: Theme.of(context).textTheme.headlineSmall?.copyWith(
          fontFamily: 'EngiSerif', fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.primary));
        final description = EngiText('Manage your projects and collaborations.',
          style: Theme.of(context).textTheme.bodyMedium);
        final heading = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          title, const SizedBox(height: 4), description,
        ]);
        final action = EngiBrowseAction(label: 'Publish a project', onPressed: _create);
        return area.maxWidth >= 560
          ? Row(children: [Expanded(child: heading), const SizedBox(width: 12), action])
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              heading, const SizedBox(height: 12), action,
            ]);
      }),
      const SizedBox(height: 18),
      TextField(controller: _search,
        decoration: InputDecoration(
          hintText: 'Search my projects...',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _search.text.isEmpty ? null : IconButton(tooltip: 'Clear project search', onPressed: () {
            _search.clear();
            unawaited(_load());
          }, icon: const Icon(Icons.close)),
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        onChanged: _searchChanged, onSubmitted: _submitSearch,
      ),
      const SizedBox(height: 10),
      // Use the shared results, filter, refresh, invitations and management
      // controls without a second workspace header or category sidebar.
      _gallery(wide: true),
    ]),
  );

  String get searchHint => _saved ? 'Search saved projects...' : _mine ? 'Search my projects...' : 'Search projects...';

  void searchChanged(String value) {
    if (_search.text != value) _search.text = value;
    _searchChanged(value);
  }

  void submitSearch(String value) {
    if (_search.text != value) _search.text = value;
    _submitSearch(value);
  }

  void clearSearch() {
    _search.clear();
    unawaited(_load());
  }

  void _syncHeaderSearch() {
    final binding = widget.headerSearch;
    if (binding == null || !widget.active) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.active && identical(binding, widget.headerSearch)) {
        binding.sync(searchHint, _search.text, _recentSearches);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    _syncHeaderSearch();
    return widget.embedded ? _embeddedContent() : Column(children: [
    if (widget.headerSearch == null) EngiWorkspaceHeader(controller: _search, showWelcome: false, scopeLabel: 'Filter projects',
      hint: _saved ? 'Search saved projects...' : _mine ? 'Search my projects...' : 'Search hardware projects...',
      searchTooltip: 'Search projects', maxLength: 160,
      onChanged: _searchChanged, onSubmitted: _submitSearch,
      recentSearches: _recentSearches,
      onClear: () { _search.clear(); unawaited(_load()); }),
    Expanded(child: LayoutBuilder(builder: (context, area) {
      final inset = _compact ? (area.maxWidth < 600 ? 10.0 : 12.0) : EngiContent.insetFor(area.maxWidth);
      final horizontalInset = EngiBrowseMetrics.horizontalInset(area.maxWidth);
      final contentWidth = area.maxWidth - 2 * horizontalInset;
      final desktop = EngiBrowseMetrics.desktop(contentWidth);
      final emptySaved = _compact && _saved && _hasResults && !_loading && _error == null && _items.isEmpty && !_filtered;
      final showSidebar = desktop && !emptySaved;
      return Padding(padding: EdgeInsetsDirectional.fromSTEB(horizontalInset, inset, 0, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: EdgeInsetsDirectional.only(end: horizontalInset), child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              HardwareProjectsHero(onCreate: _create, compact: _compact),
              SizedBox(height: _compact ? 12 : 20),
              HardwareProjectsTabs(mine: _mine, onChanged: _changeTab, saved: _saved,
                compact: _compact, onSaved: widget.enableSaved ? _showSaved : null),
              SizedBox(height: _compact ? 14 : 22),
            ],
          )),
          Expanded(child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (showSidebar) ...[
              SizedBox(width: _compact ? EngiMarketplaceMetrics.sidebarWidth(contentWidth) : EngiBrowseMetrics.sidebarWidth(contentWidth), child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
                child: SingleChildScrollView(controller: _sidebarScroll, primary: false,
                  padding: const EdgeInsets.only(bottom: 20), child: _filters(vertical: true)),
              )),
              SizedBox(width: _compact ? EngiMarketplaceMetrics.sidebarGap : EngiBrowseMetrics.sidebarGap),
            ],
            Expanded(child: EngiBackToTop(controller: _browseScroll, child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
              child: Scrollbar(controller: _browseScroll, scrollbarOrientation: context.isArabic ? ScrollbarOrientation.left : ScrollbarOrientation.right,
                thumbVisibility: desktop, child: SingleChildScrollView(
                  controller: _browseScroll, primary: false,
                  padding: EdgeInsetsDirectional.only(end: horizontalInset, bottom: 24),
                  child: _gallery(wide: desktop || emptySaved),
                )),
            ))),
          ])),
        ]),
      );
    })),
  ]);
  }
}

String? privateProjectCoverPath(HardwareProject project) {
  final path = project.coverImageUrl;
  if (path == null || project.status == null) return null;
  if (!RegExp(r'^/projects/[a-f0-9-]{36}/private-images/[a-f0-9-]{36}$').hasMatch(path) ||
      !path.startsWith('/projects/${project.id}/private-images/')) {
    return null;
  }
  return path;
}

class _PrivateProjectCover extends StatefulWidget {
  const _PrivateProjectCover({super.key, required this.repository, required this.path,
    required this.placeholder});
  final HardwareProjectsRepository repository;
  final String path;
  final Widget placeholder;

  @override
  State<_PrivateProjectCover> createState() => _PrivateProjectCoverState();
}

class _PrivateProjectCoverState extends State<_PrivateProjectCover> {
  late final Future<Uint8List> _image = widget.repository.privateImage(widget.path);

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
    future: _image, builder: (context, snapshot) {
      if (snapshot.hasData) {
        return Image.memory(snapshot.data!, fit: BoxFit.contain,
          errorBuilder: (_, _, _) => widget.placeholder);
      }
      if (snapshot.hasError) return widget.placeholder;
      return const Center(child: CircularProgressIndicator());
    });
}

/// Stable loading placeholders retain the shape of the real cards.
class _ProjectLoadingGrid extends StatelessWidget {
  const _ProjectLoadingGrid();

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, area) {
    final columns = EngiBrowseMetrics.columns(area.maxWidth);
    final scheme = Theme.of(context).colorScheme;
    Widget line(double width) => FractionallySizedBox(widthFactor: width,
      alignment: Alignment.centerLeft, child: Container(height: 12,
        decoration: BoxDecoration(color: scheme.onSurface.withValues(alpha: .09),
          borderRadius: BorderRadius.circular(6))));
    return Semantics(label: 'Loading projects', child: ExcludeSemantics(
      child: GridView.count(crossAxisCount: columns, shrinkWrap: true, primary: false,
        physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: EngiBrowseMetrics.gap, crossAxisSpacing: EngiBrowseMetrics.gap,
        mainAxisExtent: EngiBrowseMetrics.cardHeight(context, EngiBrowseMetrics.cardWidth(area.maxWidth)),
        children: List.generate(columns, (_) => Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: scheme.surface, borderRadius: BorderRadius.circular(18),
            border: Border.all(color: scheme.outlineVariant.withValues(alpha: .65))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(height: EngiBrowseMetrics.mediaHeight, color: scheme.onSurface.withValues(alpha: .07)),
            Expanded(child: Padding(padding: const EdgeInsets.all(15), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                line(.44), const SizedBox(height: 14), line(.9),
                const SizedBox(height: 8), line(.7), const SizedBox(height: 14),
                line(.95), const SizedBox(height: 8), line(.6),
                const Spacer(), const Divider(), line(.48),
              ],
            ))),
          ]),
        )),
      ),
    ));
  });
}

class HardwareProjectCard extends StatelessWidget {
  const HardwareProjectCard({super.key, required this.project, required this.repository, required this.onTap, this.saveControl, this.onAuthor});
  final HardwareProject project;
  final HardwareProjectsRepository repository;
  final VoidCallback onTap;
  final Widget? saveControl;
  final VoidCallback? onAuthor;

  @override
  Widget build(BuildContext context) {
    final url = repository.coverUrl(project);
    final scheme = Theme.of(context).colorScheme;
    final placeholder = ColoredBox(color: scheme.surfaceContainerHighest, child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(hardwareFieldIcon(project.category.name), size: 42, color: scheme.primary),
      const SizedBox(height: 8), const EngiText('No cover image'),
    ])));
    final statusColor = switch (project.status) {
      'APPROVED' => EngiColors.accentDark,
      'PENDING' => const Color(0xFF825510),
      'REJECTED' => const Color(0xFF9B352D),
      'DRAFT' => EngiColors.muted,
      _ => EngiColors.primary,
    };
    return EngiBrowseCard(
      onTap: onTap,
      media: Stack(fit: StackFit.expand, children: [
        ColoredBox(color: scheme.surfaceContainerHighest),
        if (project.status != null && privateProjectCoverPath(project) != null)
          _PrivateProjectCover(key: ValueKey((project.id, project.revision, project.coverImageUrl)),
            repository: repository, path: privateProjectCoverPath(project)!, placeholder: placeholder)
        else
          url == null ? placeholder : Image.network(url, fit: BoxFit.contain,
            errorBuilder: (_, _, _) => placeholder),
        PositionedDirectional(start: 7, top: 8, end: saveControl == null ? 7 : 48, child: Align(alignment: AlignmentDirectional.centerStart,
          child: Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(color: statusColor, borderRadius: BorderRadius.circular(6)),
            child: EngiText(project.status == null ? hardwareProjectTypeLabel(project.type) : hardwareProjectStatusLabel(project.status!),
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w600))))),
        if (saveControl != null) PositionedDirectional(top: 2, end: 2, child: saveControl!),
      ]),
      body: Column(mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start, children: [
        EngiText(project.category.name, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: EngiBrowseCard.categoryStyle(context)),
        const SizedBox(height: 5),
        Text(project.title, maxLines: 2, overflow: TextOverflow.ellipsis,
          style: EngiBrowseCard.titleStyle(context)),
        const SizedBox(height: 4),
        Text(project.shortDescription.isEmpty ? 'No summary added yet.' : project.shortDescription,
          maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
      ]),
      footer: LayoutBuilder(builder: (context, area) {
        final authorContent = Row(children: [
          ProfileAvatar(name: project.ownerName, url: project.ownerAvatarUrl, radius: 10),
          const SizedBox(width: 5),
          Expanded(child: Text(project.members.isEmpty ? project.ownerName : '${project.ownerName} +${project.members.length}', maxLines: 1, overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600))),
        ]);
        final author = onAuthor == null ? authorContent : InkWell(
          onTap: onAuthor, mouseCursor: SystemMouseCursors.click,
          child: authorContent);
        final action = EngiBrowseCard.details(onTap, showArrow: false);
        if (area.maxWidth < 165 || MediaQuery.textScalerOf(context).scale(14) > 20) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            author, Align(alignment: Alignment.centerRight, child: action),
          ]);
        }
        return Row(children: [Expanded(child: author), const SizedBox(width: 6), action]);
      }),
    );
  }
}


class HardwareProjectOverview extends StatefulWidget {
  const HardwareProjectOverview({super.key, required this.repository, required this.project, required this.mine, this.favorites, this.projectFavorites, this.onSavedChanged,
    this.onBack, this.backLabel = 'Back to projects',this.focusCommentId,this.focusParentId});
  final HardwareProjectsRepository repository;
  final HardwareProject project;
  final bool mine;
  final FavoritesStore? favorites;
  final ProjectFavoritesStore? projectFavorites;
  final VoidCallback? onSavedChanged;
  final VoidCallback? onBack;
  final String backLabel;
  final String? focusCommentId,focusParentId;
  @override
  State<HardwareProjectOverview> createState() => _HardwareProjectOverviewState();
}
class _HardwareProjectOverviewState extends State<HardwareProjectOverview> {
  late Future<HardwareProject> _detail;
  ProjectFavoritesStore? _localFavorites;
  ProjectFavoritesStore? get _detailFavorites => widget.projectFavorites ?? _localFavorites;

  @override
  void initState() {
    super.initState();
    _detail = widget.repository.detail(widget.project.id, mine: widget.mine);
    if (widget.projectFavorites == null && authSession.isAuthenticated) {
      _localFavorites = ProjectFavoritesStore(widget.repository);
      unawaited(_localFavorites!.load());
    }
  }

  @override
  void dispose() {
    _localFavorites?.dispose();
    super.dispose();
  }

  Widget _panel({required Widget child}) => EngiDetailsPanel(padding: const EdgeInsets.all(24), child: child);

  Widget _heading(String label, IconData icon) => Row(children: [
    Container(width: 38, height: 38, decoration: BoxDecoration(
      color: EngiColors.accent.withValues(alpha: .12), borderRadius: BorderRadius.circular(10)),
      child: Icon(icon, color: Theme.of(context).colorScheme.secondary, size: 21)),
    const SizedBox(width: 10),
    Expanded(child: EngiText(label, style: Theme.of(context).textTheme.titleLarge?.copyWith(
      fontFamily: 'EngiSerif', fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.primary))),
  ]);

  Widget _tag(String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
    decoration: BoxDecoration(
      color: EngiColors.accent.withValues(alpha: .10),
      borderRadius: BorderRadius.circular(8),
    ),
    child: EngiText(label, style: TextStyle(
      color: Theme.of(context).colorScheme.secondary, fontWeight: FontWeight.w700, fontSize: 12)),
  );

  Widget _fact(IconData icon, String label, String value) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(width: 34, height: 34, decoration: BoxDecoration(
        color: EngiColors.accent.withValues(alpha: .09), borderRadius: BorderRadius.circular(9)),
        child: Icon(icon, color: Theme.of(context).colorScheme.secondary, size: 19)),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        EngiText(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 4),
        Text(value, style: Theme.of(context).textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700)),
      ])),
    ]),
  );

  Widget _cover(HardwareProject p) {
    final url = widget.repository.coverUrl(p) ?? widget.repository.coverUrl(widget.project);
    final placeholder = ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(hardwareFieldIcon(p.category.name), size: 64, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 12),
        const EngiText('No cover image'),
      ])),
    );
    return ClipRRect(borderRadius: BorderRadius.circular(EngiRadius.md),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: url == null ? placeholder : Image.network(url, fit: BoxFit.contain,
          errorBuilder: (_, _, _) => placeholder,
          loadingBuilder: (_, child, progress) => progress == null
            ? child : const Center(child: CircularProgressIndicator())),
      ),
    );
  }

  Widget _intro(HardwareProject p) => _panel(child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisAlignment: MainAxisAlignment.start, children: [
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Wrap(spacing: 8, runSpacing: 8, children: [
          if (p.status == null) _tag('Engineering project'),
          if (p.status != null) _tag(hardwareProjectStatusLabel(p.status!)),
        ])),
        if (authSession.isAuthenticated && (p.status == null || p.status == 'APPROVED')) ...[
          const SizedBox(width: 8),
          ProjectLikeControl(key: ValueKey('like-${p.id}'), repository: widget.repository,
            projectId: p.id, onOpenProfile: (id) => Navigator.of(context).push<void>(
              MaterialPageRoute(builder: (_) => PublicProfileScreen(userId: id,
                favorites: widget.favorites, projectFavorites: widget.projectFavorites,
                onSavedChanged: widget.onSavedChanged)))),
        ],
        if (_detailFavorites != null && (p.status == null || p.status == 'APPROVED')) ...[
          const SizedBox(width: 8),
          ProjectSaveButton(store: _detailFavorites!, projectId: p.id,
            onChanged: widget.onSavedChanged),
        ],
      ]),
      const SizedBox(height: 16),
      Text(p.title, style: Theme.of(context).textTheme.headlineMedium?.copyWith(
        fontFamily: 'EngiSerif', fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.primary)),
      if (p.shortDescription.trim().isNotEmpty) ...[
        const SizedBox(height: 10),
        Text(p.shortDescription, style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.5)),
      ],
      ]),
      if (authSession.isAuthenticated && (p.status == null || p.status == 'APPROVED')) ...[
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 6, children: [
          PopupMenuButton<String>(
            tooltip: context.isArabic ? 'مشاركة المشروع' : 'Share project',
            position: PopupMenuPosition.under,
            itemBuilder: (ctx) => [
              PopupMenuItem(value:'community',child:ListTile(contentPadding:EdgeInsets.zero,
                leading:const Icon(Icons.forum_outlined),title:Text(ctx.isArabic ? 'مشاركة في المجتمع' : 'Share to community'))),
              PopupMenuItem(value:'message',child:ListTile(contentPadding:EdgeInsets.zero,
                leading:const Icon(Icons.send_outlined),title:Text(ctx.isArabic ? 'إرسال برسالة' : 'Send in message'))),
            ],
            onSelected: (destination) async {
              final bool? shared = destination == 'community'
                ? await shareProjectToCommunity(context, p.id, p.title)
                : await showDialog<bool>(context: context, barrierDismissible: false,
                  builder: (_) => CommunitySendPostDialog(postId: p.id, project: true));
              if (!mounted || shared != true) return;
              soundService.play(EngiSound.success);
              ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content:
                Text(context.isArabic ? 'تمت المشاركة' : 'Project shared')));
            },
            child: Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:10),
              child: Row(mainAxisSize:MainAxisSize.min,children:[
                const Icon(Icons.share_outlined,size:18),const SizedBox(width:8),
                Text(context.isArabic ? 'مشاركة' : 'Share'),const SizedBox(width:5),
                const Icon(Icons.expand_more,size:16),
              ]))),
          if (p.ownerId != null && p.ownerId != authSession.user?.id)
            TextButton.icon(icon: const Icon(Icons.flag_outlined), label: Text(context.isArabic ? 'إبلاغ' : 'Report'),
              onPressed: () => showProjectReport(context, widget.repository, p.id)),
        ]),
      ],
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 18),
      const Divider(height: 1),
      const SizedBox(height: 12),
      if (p.members.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 6),
        child: Text('Project team · ${p.members.length + 1} members',
          style: Theme.of(context).textTheme.titleSmall)),
      _ProjectAuthor(key: ValueKey(p.ownerId), name: p.ownerName, userId: p.ownerId,
         avatarUrl: p.ownerAvatarUrl, username: p.ownerUsername, role: p.members.isEmpty ? 'Project author' : 'Project owner',
         favorites: widget.favorites, projectFavorites: widget.projectFavorites, onSavedChanged: widget.onSavedChanged),
      for (final member in p.members)
        _ProjectAuthor(key: ValueKey(member.id), name: member.name, userId: member.id, avatarUrl: member.avatarUrl,
          username: member.username, role: 'Co-author',
          favorites: widget.favorites, projectFavorites: widget.projectFavorites, onSavedChanged: widget.onSavedChanged),
      if (p.rejectionReason?.trim().isNotEmpty == true) ...[
        const SizedBox(height: 16),
        Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.errorContainer.withValues(alpha: .55),
          borderRadius: BorderRadius.circular(10)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.info_outline, color: Theme.of(context).colorScheme.onErrorContainer),
            const SizedBox(width: 10),
            Expanded(child: Text('Review: ${p.rejectionReason}', style: TextStyle(
              color: Theme.of(context).colorScheme.onErrorContainer))),
          ])),
      ],
      ]),
    ],
  ));

  Widget _technical(HardwareProject p) => _panel(child: Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      _heading('Technical information', Icons.memory_outlined),
      _fact(Icons.category_outlined, 'Engineering field', p.category.name),
      _fact(Icons.folder_outlined, 'Project type', hardwareProjectTypeLabel(p.type)),
      if (p.processor.trim().isNotEmpty)
        _fact(Icons.developer_board_outlined, 'Controller / processor', p.processor),
      if (p.university.trim().isNotEmpty)
        _fact(Icons.school_outlined, 'University', p.university),
      if (p.estimatedBuildCostIls != null)
        _fact(Icons.payments_outlined, 'Estimated build cost',
          '₪ ${p.estimatedBuildCostIls}'),
      if (p.publishedAt != null)
        _fact(Icons.calendar_today_outlined, 'Published',
          MaterialLocalizations.of(context).formatShortDate(p.publishedAt!.toLocal())),
      if (p.technologies.isNotEmpty) ...[
        const SizedBox(height: 20),
        const Divider(),
        const SizedBox(height: 8),
        Text('Technologies', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final technology in p.technologies) _tag(technology),
        ]),
      ],
    ],
  ));

  Widget _description(HardwareProject p) => _panel(child: Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      _heading('About the project', Icons.description_outlined),
      const SizedBox(height: 16),
      if (p.description.trim().isEmpty && p.problem.trim().isEmpty && p.solution.trim().isEmpty)
        const Text('No further project details have been added.'),
      if (p.description.trim().isNotEmpty)
        SelectableText(p.description, style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.65)),
      for (final (label, value, icon) in [
        ('Problem', p.problem, Icons.lightbulb_outline),
        ('Solution', p.solution, Icons.task_alt),
      ])
        if (value.trim().isNotEmpty) ...[
          const SizedBox(height: 20),
          const Divider(),
          const SizedBox(height: 12),
          _heading(label, icon),
          const SizedBox(height: 10),
          SelectableText(value, style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.65)),
        ],
    ],
  ));

  void _openProduct(String id, String name) {
    Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => Scaffold(
      appBar: AppBar(title: const EngiText('Marketplace product')),
      body: ComponentsScreen(initialComponentId: id, initialSearch: name, favorites: widget.favorites,
         projectFavorites: widget.projectFavorites, onProjectSavedChanged: widget.onSavedChanged),
    )));
  }

  Widget _content(HardwareProject p) => LayoutBuilder(builder: (context, area) {
    final wide = area.maxWidth >= 740;
    final gallery = ProjectOverviewSections(key: ValueKey('images-${p.id}'), repository: widget.repository,
      projectId: p.id, mine: widget.mine, section: 'images', fallback: _cover(p));
    final parts = ProjectOverviewSections(key: ValueKey('components-${p.id}'), repository: widget.repository,
      projectId: p.id, mine: widget.mine, section: 'components', onOpenProduct: _openProduct);
    final resources = ProjectOverviewSections(key: ValueKey('resources-${p.id}'), repository: widget.repository,
      projectId: p.id, mine: widget.mine, section: 'resources');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      EngiDetailsPair(
        left: EngiDetailsPanel(padding: const EdgeInsets.all(10), child: gallery),
        right: _intro(p), wide: wide, equalHeight: false),
      const SizedBox(height: 20),
      EngiDetailsPair(left: _description(p), right: _technical(p), wide: wide,
        leftFlex: 6, rightFlex: 4),
      const SizedBox(height: 20),
      EngiDetailsPair(left: parts, right: resources, wide: wide,
        leftFlex: 6, rightFlex: 4),
      if (authSession.isAuthenticated && (p.status == null || p.status == 'APPROVED')) ...[
        const SizedBox(height: 20),
        ProjectDiscussion(key: ValueKey('discussion-${p.id}'), repository: widget.repository, projectId: p.id,
          focusCommentId:widget.focusCommentId,focusParentId:widget.focusParentId,
          onOpenProfile: (id) => Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) =>
            PublicProfileScreen(userId: id, favorites: widget.favorites, projectFavorites: widget.projectFavorites,
              onSavedChanged: widget.onSavedChanged)))),
      ],
    ]);
  });

  @override
  Widget build(BuildContext context) {
    final page = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      EngiDetailsBreadcrumb(alignToContent: true, children: [
        TextButton.icon(onPressed: widget.onBack ?? () => Navigator.maybePop(context),
          icon: const Icon(Icons.arrow_back), label: EngiText(widget.backLabel)),
        const Icon(Icons.chevron_right, size: 16),
        EngiText(widget.project.category.name),
        const SizedBox(width: 8),
        const Icon(Icons.chevron_right, size: 16),
        EngiText(hardwareProjectTypeLabel(widget.project.type)),
      ]),
      Expanded(child: EngiPageScroll(
      key: ValueKey('project-details-${widget.project.id}'),
      showBackToTop: true,
      child: FutureBuilder<HardwareProject>(future: _detail, builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.hasError) {
          return Center(child: Column(children: [
            const EngiText('Project unavailable.'),
            TextButton(onPressed: () => setState(() {
              _detail = widget.repository.detail(widget.project.id, mine: widget.mine);
            }),
              child: const EngiText('Retry')),
          ]));
        }
        return TweenAnimationBuilder<double>(
          key: ValueKey(snapshot.data!.id), tween: Tween(begin: 0.0, end: 1.0),
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          builder: (_, value, child) => Opacity(opacity: value, child: child),
          child: _content(snapshot.data!),
        );
      }),
    )),
    ]);
    return widget.onBack == null ? Scaffold(body: SafeArea(child: page)) : page;
  }
}


class _ProjectAuthor extends StatelessWidget {
  const _ProjectAuthor({super.key, required this.name, this.userId, this.role = 'Project author', this.avatarUrl, this.username = '',
    this.favorites, this.projectFavorites, this.onSavedChanged});
  final FavoritesStore? favorites;
  final ProjectFavoritesStore? projectFavorites;
  final VoidCallback? onSavedChanged;
  final String name, role, username;
  final String? userId, avatarUrl;

  @override
  Widget build(BuildContext context) {
      final memberId = userId;
      return Material(
        color: Theme.of(context).colorScheme.surfaceContainerHigh.withValues(alpha: .65),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          hoverColor: EngiColors.accent.withValues(alpha: .10),
          onTap: memberId == null ? null : () => Navigator.of(context).push<void>(
            MaterialPageRoute(builder: (_) => PublicProfileScreen(userId: memberId, favorites: favorites,
               projectFavorites: projectFavorites, onSavedChanged: onSavedChanged))),
          child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [
            ProfileAvatar(name: name, url: avatarUrl, radius: 22),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
              if (username.isNotEmpty) Text('@$username', style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 3),
              Text(memberId == null ? role : '$role · View profile',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.secondary)),
            ])),
            if (memberId != null) Icon(Icons.chevron_right, color: Theme.of(context).colorScheme.secondary),
          ])),
        ),
      );
  }
}
