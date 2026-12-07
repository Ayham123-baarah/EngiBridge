import 'dart:async';
import 'package:flutter/material.dart';
import '../design_system/design_tokens.dart';
import '../design_system/widgets/engi_page_scroll.dart';
import '../models/hardware_project.dart';
import '../services/hardware_projects_repository.dart';

class HardwareProjectsScreen extends StatefulWidget {
  const HardwareProjectsScreen({super.key, this.repository = const HardwareProjectsRepository(),
    this.refreshVersion = 0});
  final HardwareProjectsRepository repository;
  final int refreshVersion;

  @override
  State<HardwareProjectsScreen> createState() => _HardwareProjectsScreenState();
}

class _HardwareProjectsScreenState extends State<HardwareProjectsScreen> {
  final _search = TextEditingController();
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
    final created = await showDialog<bool>(context: context,
      builder: (_) => _DraftDialog(repository: widget.repository, categories: _categories));
    if (!mounted || created != true) return;
    setState(() { _mine = true; _search.clear(); _category = null; _type = null; });
    await _load();
  }

  Future<void> _open(HardwareProject project) async {
    await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) =>
      _ProjectOverview(repository: widget.repository, project: project, mine: _mine)));
  }

  @override
  Widget build(BuildContext context) => EngiPageScroll(
    padding: EdgeInsets.all(EngiContent.insetFor(MediaQuery.sizeOf(context).width)),
    showBackToTop: true,
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [EngiColors.primary, Color(0xFF794532)]),
          borderRadius: BorderRadius.circular(EngiRadius.lg),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            Icon(Icons.memory_outlined, color: EngiColors.accent, size: 23),
            SizedBox(width: 8),
            Text('BUILD. SHARE. INSPIRE.', style: TextStyle(color: EngiColors.canvas,
              fontSize: 11, letterSpacing: 1.6, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 14),
          Text('Hardware Projects', style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            fontFamily: 'EngiSerif', color: EngiColors.surface, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          const Text('Discover real engineering builds, share your own work, and find the components behind every idea.',
            style: TextStyle(color: EngiColors.canvas, height: 1.5)),
          const SizedBox(height: 18),
          FilledButton.icon(onPressed: _create, style: FilledButton.styleFrom(
            backgroundColor: EngiColors.accent, foregroundColor: EngiColors.accentInk),
            icon: const Icon(Icons.add), label: const Text('Create project draft')),
        ]),
      ),
      const SizedBox(height: 24),
      Wrap(spacing: 10, runSpacing: 8, children: [
        ChoiceChip(label: const Text('Explore projects'), selected: !_mine, onSelected: (_) => _changeTab(false)),
        ChoiceChip(label: const Text('My projects'), selected: _mine, onSelected: (_) => _changeTab(true)),
      ]),
      const SizedBox(height: 18),
      TextField(controller: _search, maxLength: 160, onChanged: _searchChanged,
        decoration: InputDecoration(counterText: '', prefixIcon: const Icon(Icons.search),
          hintText: _mine ? 'Search my projects' : 'Search hardware projects',
          suffixIcon: IconButton(tooltip: 'Clear search', onPressed: () { _search.clear(); unawaited(_load()); },
            icon: const Icon(Icons.close)))),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        ChoiceChip(label: const Text('All fields'), selected: _category == null,
          onSelected: (_) { setState(() => _category = null); unawaited(_load()); }),
        for (final category in _categories)
          ChoiceChip(label: Text(category.name), selected: _category == category.id,
            onSelected: (_) { setState(() => _category = category.id); unawaited(_load()); }),
      ]),
      if (_categoryError != null)
        TextButton.icon(onPressed: _loadCategories, icon: const Icon(Icons.refresh), label: Text(_categoryError!)),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        const Text('Project type:', style: TextStyle(fontWeight: FontWeight.w600)),
        for (final type in <String?>[null, 'GRADUATION', 'COURSE', 'PERSONAL'])
          FilterChip(label: Text(type == null ? 'All types' : hardwareProjectTypeLabel(type)),
            selected: _type == type, onSelected: (_) { setState(() => _type = type); unawaited(_load()); }),
      ]),
      const SizedBox(height: 24),
      Row(children: [
        Expanded(child: Text(_mine ? 'Your projects' : 'Discover projects',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontFamily: 'EngiSerif', fontWeight: FontWeight.w700))),
        IconButton(onPressed: _loading ? null : () => unawaited(_load()),
          tooltip: 'Refresh projects', icon: const Icon(Icons.refresh)),
      ]),
      const SizedBox(height: 10),
      if (_loading) const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator()))
      else if (_items.isEmpty && _error == null)
        Card(margin: EdgeInsets.zero, child: Padding(padding: const EdgeInsets.all(32),
          child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.inventory_2_outlined, size: 52, color: EngiColors.accentDark),
            const SizedBox(height: 14),
            Text(_mine ? 'No projects yet' : 'No matching projects',
              style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(_mine ? 'Create a draft to start sharing your hardware work.'
              : 'Approved hardware projects will appear here. Try a different filter or check back later.',
              textAlign: TextAlign.center),
            const SizedBox(height: 16),
            if (_mine) OutlinedButton.icon(onPressed: _create, icon: const Icon(Icons.add),
              label: const Text('Create draft')),
          ])))),
      if (!_loading && _items.isNotEmpty)
        LayoutBuilder(builder: (context, area) {
          final columns = area.maxWidth >= 990 ? 3 : area.maxWidth >= 610 ? 2 : 1;
          return GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
            primary: false, itemCount: _items.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: columns,
              crossAxisSpacing: 16, mainAxisSpacing: 16, mainAxisExtent: 330),
            itemBuilder: (context, index) => _ProjectCard(project: _items[index],
              repository: widget.repository, onTap: () => _open(_items[index])));
        }),
      if (_error != null) Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Center(child:
        Column(children: [Text(_error!, textAlign: TextAlign.center),
          TextButton.icon(onPressed: () => unawaited(_load(append: _items.isNotEmpty)),
            icon: const Icon(Icons.refresh), label: const Text('Retry'))]))),
      if (_more && !_loading && _error == null) Padding(padding: const EdgeInsets.only(top: 20), child: Center(
        child: OutlinedButton(onPressed: _loadingMore ? null : () => unawaited(_load(append: true)),
          child: Text(_loadingMore ? 'Loading…' : 'Load more')))),
    ]),
  );
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({required this.project, required this.repository, required this.onTap});
  final HardwareProject project;
  final HardwareProjectsRepository repository;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final url = repository.coverUrl(project);
    final placeholder = Container(color: EngiColors.surface, child: const Center(
      child: Icon(Icons.precision_manufacturing_outlined, color: EngiColors.accentDark, size: 48)));
    return Card(clipBehavior: Clip.antiAlias, margin: EdgeInsets.zero,
      child: InkWell(onTap: onTap, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(height: 145, child: url == null ? placeholder : Image.network(url,
          fit: BoxFit.cover, errorBuilder: (_, _, _) => placeholder)),
        Expanded(child: Padding(padding: const EdgeInsets.all(14), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(project.category.name.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: .7, color: EngiColors.accentDark)),
            const SizedBox(height: 5),
            Text(project.title, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(project.shortDescription, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall),
            const Spacer(),
            Text(project.status == null ? hardwareProjectTypeLabel(project.type) : hardwareProjectStatusLabel(project.status!),
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: EngiColors.accentDark, fontWeight: FontWeight.w600)),
            const SizedBox(height: 5),
            Row(children: [const Icon(Icons.person_outline, size: 16), const SizedBox(width: 5),
              Expanded(child: Text(project.ownerName, maxLines: 1, overflow: TextOverflow.ellipsis)),
              const Icon(Icons.arrow_forward, size: 18)]),
          ],
        ))),
      ])),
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
