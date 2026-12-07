import 'dart:async';
import 'package:flutter/material.dart';
import '../design_system/design_tokens.dart';
import '../design_system/widgets/engi_page_scroll.dart';
import '../design_system/widgets/engi_workspace_header.dart';
import '../design_system/widgets/engi_browse_layout.dart';
import '../design_system/widgets/engi_hover.dart';
import '../design_system/widgets/hardware_project_visuals.dart';
import '../models/hardware_project.dart';
import '../services/hardware_projects_repository.dart';

class HardwareProjectsScreen extends StatefulWidget {
  const HardwareProjectsScreen({super.key, this.repository = const HardwareProjectsRepository(),
    this.refreshVersion = 0, this.displayName});
  final HardwareProjectsRepository repository;
  final int refreshVersion;
  final String? displayName;

  @override
  State<HardwareProjectsScreen> createState() => _HardwareProjectsScreenState();
}

class _HardwareProjectsScreenState extends State<HardwareProjectsScreen> {
  final _search = TextEditingController();
  final _recentSearches = <String>[];
  List<HardwareProjectCategory> _categories = [];
  List<HardwareProject> _items = [];
  Timer? _debounce;
  int _request = 0, _page = 1;
  int? _category;
  String? _type;
  bool _mine = false, _loading = true, _more = false, _loadingMore = false;
  String? _error, _categoryError;

  @override
  void initState() {
    super.initState();
    unawaited(_loadCategories());
    unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant HardwareProjectsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshVersion != widget.refreshVersion) {
      unawaited(_loadCategories());
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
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

  Future<void> _load({bool append = false}) async {
    _debounce?.cancel();
    final request = ++_request;
    final page = append ? _page + 1 : 1;
    setState(() {
      _error = null;
      _loadingMore = append;
      _loading = !append;
      if (!append) { _items = []; _more = false; }
    });
    try {
      final data = await widget.repository.page(mine: _mine, page: page,
        query: _search.text, categoryId: _category, type: _type);
      if (!mounted || request != _request) return;
      setState(() {
        _items = append ? [..._items, ...data.items.where((p) => !_items.any((old) => old.id == p.id))] : data.items;
        _page = page; _more = data.hasMore; _loading = false; _loadingMore = false;
      });
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() { _error = 'Could not load projects. Please try again.'; _loading = false; _loadingMore = false; });
    }
  }

  void _changeTab(bool mine) {
    if (_mine == mine) return;
    setState(() { _mine = mine; _search.clear(); _category = null; _type = null; });
    unawaited(_load());
  }

  void _searchChanged(String value) {
    _debounce?.cancel();
    ++_request;
    setState(() { _loading = true; _loadingMore = false; _more = false; _error = null; });
    _debounce = Timer(const Duration(milliseconds: 350), () => unawaited(_load()));
  }

  Future<void> _create() async {
    if (_categories.isEmpty) {
      await _loadCategories();
      if (!mounted || _categories.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Hardware categories unavailable. Please retry.')));
        }
        return;
      }
    }
    final created = await showDialog<bool>(context: context, barrierDismissible: false,
      builder: (_) => _DraftDialog(repository: widget.repository, categories: _categories));
    if (!mounted || created != true) return;
    setState(() { _mine = true; _search.clear(); _category = null; _type = null; });
    await _load();
  }

  Future<void> _open(HardwareProject project) async {
    await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) =>
      _ProjectOverview(repository: widget.repository, project: project, mine: _mine)));
  }

  void _resetFilters() {
    setState(() { _category = null; _type = null; _search.clear(); });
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

  Widget _typeFilter() => PopupMenuButton<String>(
    tooltip: 'Filter by project type',
    initialValue: _type ?? 'ALL',
    onSelected: (value) {
      setState(() => _type = value == 'ALL' ? null : value);
      unawaited(_load());
    },
    itemBuilder: (_) => [
      for (final type in ['ALL', 'GRADUATION', 'COURSE', 'PERSONAL'])
        CheckedPopupMenuItem(value: type, checked: (_type ?? 'ALL') == type,
          child: Text(type == 'ALL' ? 'All project types' : hardwareProjectTypeLabel(type))),
    ],
    child: DecoratedBox(decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(EngiRadius.md),
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant)),
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.tune, size: 18), const SizedBox(width: 8),
          Flexible(child: Text(_type == null ? 'All project types' : hardwareProjectTypeLabel(_type!),
            overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 8), const Icon(Icons.expand_more, size: 18),
        ]))),
  );

  bool get _filtered => _category != null || _type != null || _search.text.trim().isNotEmpty;

  Widget _categoriesPanel({required bool vertical}) {
    final entries = <HardwareProjectCategory?>[null, ..._categories];
    Widget tile(HardwareProjectCategory? category) => EngiBrowseCategoryTile(
      label: category?.name ?? 'All fields', icon: hardwareFieldIcon(category?.name),
      selected: _category == category?.id,
      onTap: () { setState(() => _category = category?.id); unawaited(_load()); },
    );
    if (vertical) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final entry in entries) tile(entry),
      ]);
    }
    return SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
      for (final entry in entries) Padding(padding: const EdgeInsets.only(right: 8),
        child: SizedBox(width: 150, height: 48, child: tile(entry))),
    ]));
  }

  Widget _filters({required bool vertical}) {
    final scheme = Theme.of(context).colorScheme;
    return Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(
      color: scheme.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: scheme.outlineVariant)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Engineering fields', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8), _categoriesPanel(vertical: vertical),
        if (_categoryError != null)
          TextButton.icon(onPressed: _loadCategories, icon: const Icon(Icons.refresh), label: Text(_categoryError!)),
        if (vertical) ...[
          const Divider(height: 24),
          Text('Project type', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8), SizedBox(width: double.infinity, child: _typeFilter()),
        ],
      ]));
  }

  Widget _results() {
    if (_loading) {
      return const Padding(padding: EdgeInsets.all(42),
        child: Center(child: CircularProgressIndicator()));
    }
    if (_items.isEmpty && _error == null) {
      final filtered = _category != null || _type != null || _search.text.trim().isNotEmpty;
      return HardwareProjectsEmpty(
        mine: _mine, filtered: filtered, onCreate: _create, onReset: _resetFilters);
    }
    return Column(children: [
      if (_items.isNotEmpty)
        LayoutBuilder(builder: (context, area) {
          final columns = area.maxWidth >= 680 ? 3 : area.maxWidth >= 440 ? 2 : 1;
          return GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
            primary: false, clipBehavior: Clip.none, itemCount: _items.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: columns,
              crossAxisSpacing: 18, mainAxisSpacing: 18, mainAxisExtent: 365 + (MediaQuery.textScalerOf(context).scale(1) - 1).clamp(0.0, 3.0).toDouble() * 180),
            itemBuilder: (context, index) => _ProjectCard(key: ValueKey(_items[index].id),
              project: _items[index], repository: widget.repository, onTap: () => _open(_items[index])));
        }),
      if (_error != null) Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Center(child:
        Column(children: [Text(_error!, textAlign: TextAlign.center),
          TextButton.icon(onPressed: () => unawaited(_load(append: _items.isNotEmpty)),
            icon: const Icon(Icons.refresh), label: const Text('Retry'))]))),
      if (_more && _error == null) Padding(padding: const EdgeInsets.only(top: 20), child: Center(
        child: OutlinedButton(onPressed: _loadingMore ? null : () => unawaited(_load(append: true)),
          child: Text(_loadingMore ? 'Loading…' : 'Load more')))),
    ]);
  }

  Widget _gallery({required bool wide}) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    if (!wide) ...[
      _typeFilter(), const SizedBox(height: 12), _filters(vertical: false),
    ],
    if (!wide) const SizedBox(height: 18),
    Row(children: [
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_mine ? 'Your projects' : 'Discover projects',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontFamily: 'EngiSerif', fontWeight: FontWeight.w700)),
        if (!_loading && _error == null)
          Text('${_items.length} projects shown${_more ? ' · more available' : ''}',
            style: Theme.of(context).textTheme.bodySmall),
      ])),
      if (_filtered) TextButton(onPressed: _resetFilters, child: const Text('Reset filters')),
      IconButton(onPressed: _loading ? null : () => unawaited(_load()),
        tooltip: 'Refresh projects', icon: const Icon(Icons.refresh)),
    ]),
    const SizedBox(height: 12),
    TweenAnimationBuilder<double>(
      key: ValueKey((_mine, _loading)),
      tween: Tween(begin: MediaQuery.disableAnimationsOf(context) ? 1.0 : .82, end: 1.0),
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      builder: (_, value, child) => Opacity(opacity: value, child: child),
      child: _results(),
    ),
  ]);

  @override
  Widget build(BuildContext context) => Column(children: [
    EngiWorkspaceHeader(controller: _search, displayName: widget.displayName,
      hint: _mine ? 'Search my projects...' : 'Search hardware projects...',
      searchTooltip: 'Search projects', maxLength: 160,
      onChanged: _searchChanged, onSubmitted: _submitSearch,
      recentSearches: _recentSearches,
      onClear: () { _search.clear(); unawaited(_load()); }),
    Expanded(child: EngiPageScroll(
    padding: EdgeInsets.all(EngiContent.insetFor(MediaQuery.sizeOf(context).width)),
    showBackToTop: true,
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      HardwareProjectsHero(onCreate: _create),
      const SizedBox(height: 20),
      HardwareProjectsTabs(mine: _mine, onChanged: _changeTab),
      const SizedBox(height: 22),
      LayoutBuilder(builder: (context, area) {
        if (area.maxWidth < 850) return _gallery(wide: false);
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: area.maxWidth >= 1050 ? 240 : 220, child: _filters(vertical: true)),
          const SizedBox(width: 20),
          Expanded(child: _gallery(wide: true)),
        ]);
      }),
    ]),
    )),
  ]);
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({super.key, required this.project, required this.repository, required this.onTap});
  final HardwareProject project;
  final HardwareProjectsRepository repository;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final url = repository.coverUrl(project);
    final scheme = Theme.of(context).colorScheme;
    final placeholder = ColoredBox(color: scheme.surfaceContainerHighest, child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(hardwareFieldIcon(project.category.name), size: 42, color: scheme.primary),
      const SizedBox(height: 8), const Text('No cover image'),
    ])));
    return EngiHover(scale: 1.012, lift: .012, shadow: true, scrollAware: true,
      child: Card(clipBehavior: Clip.antiAlias, margin: EdgeInsets.zero,
        color: const Color(0xFFFFFBF3), shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14), side: BorderSide(color: scheme.outlineVariant)),
        child: InkWell(onTap: onTap, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(height: 170, child: Stack(fit: StackFit.expand, children: [
            url == null ? placeholder : Image.network(url, fit: BoxFit.cover,
              errorBuilder: (_, _, _) => placeholder),
            Positioned(left: 10, top: 10, right: 10, child: Align(alignment: Alignment.centerLeft,
              child: Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(color: EngiColors.primary.withValues(alpha: .93),
                  borderRadius: BorderRadius.circular(6)),
                child: Text(project.status == null ? hardwareProjectTypeLabel(project.type) : hardwareProjectStatusLabel(project.status!),
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: EngiColors.canvas, fontSize: 11, fontWeight: FontWeight.w700))))),
          ])),
          Expanded(child: Padding(padding: const EdgeInsets.all(15), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(project.category.name.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: .6, color: scheme.primary)),
              const SizedBox(height: 6),
              Text(project.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 5),
              Text(project.shortDescription.isEmpty ? 'No summary added yet.' : project.shortDescription,
                maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
              const Spacer(),
              const Divider(height: 16),
              Row(children: [
                CircleAvatar(radius: 14, backgroundColor: scheme.primary.withValues(alpha: .12),
                  child: Icon(Icons.person_outline, size: 17, color: scheme.primary)),
                const SizedBox(width: 7),
                Expanded(child: Text(project.ownerName, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
                Icon(Icons.arrow_forward, color: scheme.primary, size: 18),
              ]),
            ],
          ))),
        ])),
      ),
    );
  }
}

class _DraftDialog extends StatefulWidget {
  const _DraftDialog({required this.repository, required this.categories});
  final HardwareProjectsRepository repository;
  final List<HardwareProjectCategory> categories;
  @override
  State<_DraftDialog> createState() => _DraftDialogState();
}
class _DraftDialogState extends State<_DraftDialog> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController(), _description = TextEditingController();
  String _type = 'GRADUATION';
  int? _category;
  bool _busy = false;
  String? _error;
  @override
  void dispose() { _title.dispose(); _description.dispose(); super.dispose(); }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() { _busy = true; _error = null; });
    try {
      await widget.repository.createDraft(title: _title.text, type: _type,
        categoryId: _category!, shortDescription: _description.text);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) setState(() { _busy = false; _error = 'Could not save the draft. Check My projects before retrying.'; });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(canPop: !_busy, child: AlertDialog(
    title: const Text('Create hardware project draft'),
    content: SizedBox(width: 460, child: SingleChildScrollView(child: Form(key: _form,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Your draft stays private. Add the remaining content before submitting for review.'),
        const SizedBox(height: 16),
        TextFormField(controller: _title, enabled: !_busy, maxLength: 160,
          decoration: const InputDecoration(labelText: 'Project title'),
          validator: (v) => (v ?? '').trim().isEmpty ? 'Enter a title' : null),
        DropdownButtonFormField<String>(initialValue: _type, isExpanded: true,
          decoration: const InputDecoration(labelText: 'Project type'),
          items: ['GRADUATION', 'COURSE', 'PERSONAL'].map((t) =>
            DropdownMenuItem(value: t, child: Text(hardwareProjectTypeLabel(t)))).toList(),
          onChanged: _busy ? null : (v) => setState(() => _type = v!)),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(initialValue: _category, isExpanded: true,
          decoration: const InputDecoration(labelText: 'Hardware category'),
          items: widget.categories.map((c) => DropdownMenuItem(value: c.id,
            child: Text(c.name, overflow: TextOverflow.ellipsis))).toList(),
          onChanged: _busy ? null : (v) => setState(() => _category = v),
          validator: (v) => v == null ? 'Choose a category' : null),
        const SizedBox(height: 12),
        TextFormField(controller: _description, enabled: !_busy, maxLength: 300, maxLines: 3,
          decoration: const InputDecoration(labelText: 'Short description')),
        if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      ])))),
    actions: [
      TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving…' : 'Save draft')),
    ],
  ));
}

class _ProjectOverview extends StatefulWidget {
  const _ProjectOverview({required this.repository, required this.project, required this.mine});
  final HardwareProjectsRepository repository;
  final HardwareProject project;
  final bool mine;
  @override
  State<_ProjectOverview> createState() => _ProjectOverviewState();
}
class _ProjectOverviewState extends State<_ProjectOverview> {
  late Future<HardwareProject> _detail;
  @override
  void initState() {
    super.initState();
    _detail = widget.repository.detail(widget.project.id, mine: widget.mine);
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Project overview')),
    body: EngiPageScroll(child: FutureBuilder<HardwareProject>(future: _detail, builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
      if (!snapshot.hasData || snapshot.hasError) {
        return Center(child: Column(children: [
          const Text('Project unavailable.'),
          TextButton(onPressed: () => setState(() => _detail = widget.repository.detail(widget.project.id, mine: widget.mine)),
            child: const Text('Retry')),
        ]));
      }
      final p = snapshot.data!;
      final cover = widget.repository.coverUrl(widget.project);
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (cover != null) ClipRRect(borderRadius: BorderRadius.circular(EngiRadius.lg),
          child: SizedBox(height: 250, width: double.infinity, child: Image.network(cover, fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined)))),
        const SizedBox(height: 16),
        Text(p.category.name, style: const TextStyle(color: EngiColors.accentDark, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text(p.title, style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontFamily: 'EngiSerif')),
        const SizedBox(height: 8),
        Text('${hardwareProjectTypeLabel(p.type)} · ${p.ownerName}'),
        if (p.status != null) Text(hardwareProjectStatusLabel(p.status!)),
        if (p.rejectionReason?.isNotEmpty == true) Text('Review: ${p.rejectionReason}'),
        const SizedBox(height: 20),
        for (final section in [('Summary', p.shortDescription), ('Description', p.description),
          ('Problem', p.problem), ('Solution', p.solution), ('University', p.university),
          ('Processor', p.processor), ('Technologies', p.technologies.join(', ')),
          ('Estimated cost', p.estimatedBuildCostIls == null ? '' : '₪${p.estimatedBuildCostIls}')])
          if (section.$2.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(section.$1, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 6), Text(section.$2),
            ])),
      ]);
    })),
  );
}
