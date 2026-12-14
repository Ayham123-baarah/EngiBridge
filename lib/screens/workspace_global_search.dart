import '../l10n/engi_localization.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../design_system/design_tokens.dart';
import '../design_system/widgets/profile_identity_header.dart';
import '../design_system/widgets/engi_product_card.dart';
import '../models/hardware_project.dart';
import '../models/messaging.dart';
import '../services/auth_session.dart';
import '../services/community_repository.dart';
import '../services/hardware_projects_repository.dart';
import '../services/home_products.dart';
import '../services/profile_identity_repository.dart';
import '../utils/marketplace_search.dart';

enum WorkspaceSearchScope { all, components, projects, people, posts }

class WorkspaceSearchResult {
  const WorkspaceSearchResult({required this.scope, required this.id,
    required this.title, required this.subtitle, this.imageUrl, this.project});
  final WorkspaceSearchScope scope;
  final String id, title, subtitle;
  final String? imageUrl;
  final HardwareProject? project;
}

class WorkspaceGlobalSearch extends StatefulWidget {
  const WorkspaceGlobalSearch({super.key, this.initialQuery = '',
    this.initialScope = WorkspaceSearchScope.all, this.lockedScope = false, this.communityOnly = false});
  final String initialQuery;
  final WorkspaceSearchScope initialScope;
  final bool lockedScope, communityOnly;
  @override
  State<WorkspaceGlobalSearch> createState() => _WorkspaceGlobalSearchState();
}

class _WorkspaceGlobalSearchState extends State<WorkspaceGlobalSearch> {
  late final _controller = TextEditingController(text: widget.initialQuery);
  late WorkspaceSearchScope _scope = widget.initialScope;
  final _api = AuthApi();
  Future<List<Map<String, dynamic>>>? _catalog;
  Timer? _timer;
  int _version = 0;
  bool _loading = false;
  List<WorkspaceSearchResult> _results = [];
  List<String> _errors = [];
  int _selectedIndex = 0;
  List<GlobalKey> _resultKeys = [];

  @override
  void initState() {
    super.initState();
    if (widget.initialQuery.trim().isNotEmpty) _timer = Timer(Duration.zero, _search);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    _api.close();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _products() async {
    try {
      return await (_catalog ??= loadHomeProducts(_api));
    } catch (_) {
      _catalog = null;
      rethrow;
    }
  }

  void _changed(String value) {
    _timer?.cancel();
    setState(() {
      _version++;
      _results = [];
      _resultKeys = [];
      _selectedIndex = 0;
      _errors = [];
      _loading = value.trim().isNotEmpty && value.trim() != '@';
    });
    if (_loading) _timer = Timer(const Duration(milliseconds: 350), _search);
  }

  Future<void> _search() async {
    _timer?.cancel();
    final query = _controller.text.trim();
    if (query.isEmpty || query == '@') return;
    final version = ++_version;
    final scope = widget.lockedScope ? widget.initialScope : query.startsWith('@') ? WorkspaceSearchScope.people : _scope;
    setState(() { _loading = true; _results = []; _resultKeys = []; _selectedIndex = 0; _errors = []; });
    final errors = <String>[];
    Future<List<WorkspaceSearchResult>> safe(String label,
        Future<List<WorkspaceSearchResult>> Function() load) async {
      try { return await load(); }
      catch (_) { errors.add(label); return []; }
    }
    final groups = await Future.wait([
      if (!widget.communityOnly && (scope == WorkspaceSearchScope.all || scope == WorkspaceSearchScope.components))
        safe('Components', () async {
          final products = await _products();
          final ranked = marketplaceProductSuggestions([
            for (final p in products) {...p, 'catalog_id': p['id']},
          ], query, limit: 8);
          return [
            for (final p in ranked) WorkspaceSearchResult(
              scope: WorkspaceSearchScope.components, id: '${p['id']}',
              title: '${p['name']}', subtitle: '${p['categoryName'] ?? 'Component'}',
              imageUrl: p['resolvedImageUrl'] as String?),
          ];
        }),
      if (!widget.communityOnly && (scope == WorkspaceSearchScope.all || scope == WorkspaceSearchScope.projects))
        safe('Projects', () async {
          final page = await const HardwareProjectsRepository().page(query: query);
          return [
            for (final p in page.items.take(8)) WorkspaceSearchResult(
              scope: WorkspaceSearchScope.projects, id: p.id, title: p.title,
              subtitle: '${p.category.name} · ${p.ownerName}', project: p,
              imageUrl: const HardwareProjectsRepository().coverUrl(p)),
          ];
        }),
      if (scope == WorkspaceSearchScope.all || scope == WorkspaceSearchScope.people)
        safe('People', () async {
          final List<ChatParticipant> people = await const ProfileIdentityRepository().search(query);
          return [
            for (final p in people.take(8)) WorkspaceSearchResult(
              scope: WorkspaceSearchScope.people, id: p.id, title: p.name,
              subtitle: '@${p.username}', imageUrl: p.avatarUrl),
          ];
        }),
      if (scope == WorkspaceSearchScope.all || scope == WorkspaceSearchScope.posts)
        safe('Posts', () async {
          final response = await CommunityRepository().feed(query:query);
          return [for (final p in communityItems(response).take(8)) WorkspaceSearchResult(
            scope:WorkspaceSearchScope.posts,id:p['id'] as String,
            title:(p['body'] as String).trim().isNotEmpty ? (p['body'] as String).replaceAll('\n',' ') :
              (p['reference'] as Map?)?['title'] as String? ?? 'Community post',
            subtitle:(p['author'] as Map)['name'] as String)];
        }),
    ]);
    if (!mounted || version != _version) return;
    setState(() {
      _loading = false;
      _results = groups.expand((group) => group).toList();
      _resultKeys = List.generate(_results.length, (_) => GlobalKey());
      _selectedIndex = 0;
      _errors = errors;
    });
  }

  void _submit() {
    if (!_loading && _results.isNotEmpty) {
      Navigator.pop(context, _results[_selectedIndex]);
    } else {
      unawaited(_search());
    }
  }

  void _moveSelection(int delta) {
    if (_results.isEmpty || _loading) return;
    setState(() => _selectedIndex = (_selectedIndex + delta).clamp(0, _results.length - 1).toInt());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _selectedIndex >= _resultKeys.length) return;
      final row = _resultKeys[_selectedIndex].currentContext;
      if (row != null) {
        unawaited(Scrollable.ensureVisible(row, alignment: .5,
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 120)));
      }
    });
  }

  String _label(WorkspaceSearchScope scope) => switch (scope) {
    WorkspaceSearchScope.all => 'All',
    WorkspaceSearchScope.components => 'Components',
    WorkspaceSearchScope.projects => 'Projects',
    WorkspaceSearchScope.people => 'People',
    WorkspaceSearchScope.posts => 'Posts',
  };

  Widget _leading(WorkspaceSearchResult result) {
    if (result.scope == WorkspaceSearchScope.people) {
      return ProfileAvatar(name: result.title, url: result.imageUrl, radius: 20);
    }
    if (result.scope == WorkspaceSearchScope.posts) return const CircleAvatar(child: Icon(Icons.forum_outlined));
    final fallback = Icon(result.scope == WorkspaceSearchScope.projects
      ? Icons.folder_open_outlined : Icons.memory, color: EngiColors.accentDark);
    final url = result.imageUrl;
    return Container(width: 48, height: 48, clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: EngiColors.accent.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(10)),
      child: url == null || url.isEmpty ? fallback : Image.network(url,
        fit: result.scope == WorkspaceSearchScope.projects ? BoxFit.cover : BoxFit.contain,
        webHtmlElementStrategy: result.scope == WorkspaceSearchScope.components
          ? EngiProductCard.imageStrategy(url) : WebHtmlElementStrategy.fallback,
        errorBuilder: (_, _, _) => fallback));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CallbackShortcuts(bindings: {
      const SingleActivator(LogicalKeyboardKey.arrowDown): () => _moveSelection(1),
      const SingleActivator(LogicalKeyboardKey.arrowUp): () => _moveSelection(-1),
    }, child: Dialog(
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(width: 680,
        height: (MediaQuery.sizeOf(context).height * .75).clamp(240.0, 640.0).toDouble(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: const EdgeInsets.fromLTRB(18, 12, 8, 4), child: Row(children: [
            Expanded(child: Text(widget.communityOnly ? (context.isArabic?'البحث في المجتمع':'Search community') : widget.lockedScope ? '${context.tr('Search')} ${context.tr(_label(widget.initialScope))}' : context.tr('Search EngiBridge'), style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
            IconButton(tooltip: context.tr('Close search'), onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
          ])),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: TextField(
            key: const ValueKey('workspace-search-query'), controller: _controller,
            autofocus: true, maxLength: 80, onChanged: _changed, onSubmitted: (_) => _submit(),
            decoration: InputDecoration(counterText: '', prefixIcon: const Icon(Icons.search),
              hintText: widget.communityOnly ? (context.isArabic?'ابحث عن منشور أو عضو...':'Search posts or members...') : widget.lockedScope ? '${context.tr('Search')} ${context.tr(_label(widget.initialScope))}...' : context.tr('Search components, projects, people or posts...'),
              suffixIcon: IconButton(tooltip: context.tr('Clear search'), onPressed: () {
                _controller.clear(); _changed('');
              }, icon: const Icon(Icons.close))))),
          if (!widget.lockedScope) Padding(padding: const EdgeInsets.all(12), child: Wrap(spacing: 8, children: [
            for (final scope in WorkspaceSearchScope.values)
              if (!widget.communityOnly || const [WorkspaceSearchScope.all,WorkspaceSearchScope.posts,WorkspaceSearchScope.people].contains(scope))
              ChoiceChip(label: EngiText(_label(scope)),
                selected: (_controller.text.trim().startsWith('@') ? WorkspaceSearchScope.people : _scope) == scope,
                onSelected: (_) {
                  setState(() {
                    _scope = scope;
                    if (scope != WorkspaceSearchScope.people && _controller.text.startsWith('@')) {
                      _controller.text = _controller.text.substring(1);
                    }
                  });
                  _changed(_controller.text);
                }),
          ])),
          const Divider(height: 1),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          if (_errors.isNotEmpty)
            Padding(padding: const EdgeInsets.all(12), child: TextButton(
              onPressed: _search, child: Text('Unavailable: ${_errors.join(', ')}. Retry'))),
          Expanded(child: _results.isEmpty
            ? Center(child: EngiText(_loading ? 'Searching…' :
                _controller.text.trim().isEmpty || _controller.text.trim() == '@'
                  ? (widget.lockedScope ? (context.isArabic ? 'ابحث في ${context.tr(_label(widget.initialScope))}.' : 'Type to search ${_label(widget.initialScope).toLowerCase()}.') : widget.communityOnly ? (context.isArabic?'ابحث عن منشور أو عضو.':'Type a post or member name.') : 'Type a name, component, project or post to get started.') : _errors.isNotEmpty
                    ? 'Some searches could not be completed.' : 'No matching results.',
                textAlign: TextAlign.center))
            : SingleChildScrollView(padding: const EdgeInsets.symmetric(vertical: 8), child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(padding: const EdgeInsets.fromLTRB(18, 4, 18, 6),
                child: Text(context.isArabic ? 'عدد النتائج: ${_results.length}' : '${_results.length} results shown', style: theme.textTheme.bodySmall)),
              for (final scope in WorkspaceSearchScope.values.skip(1))
                if (_results.any((r) => r.scope == scope)) ...[
                  Padding(padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
                    child: Text(context.isArabic ? context.tr(_label(scope)) : _label(scope).toUpperCase(), style: theme.textTheme.labelSmall?.copyWith(
                      color: EngiColors.accentDark, letterSpacing: 1.2, fontWeight: FontWeight.w700))),
                  for (final result in _results.where((r) => r.scope == scope))
                    ListTile(key: _resultKeys[_results.indexOf(result)], leading: _leading(result),
                      selected: _results.indexOf(result) == _selectedIndex,
                      selectedTileColor: EngiColors.accent.withValues(alpha: .08),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      title: Text(result.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(result.subtitle.split(' · ').map(context.tr).join(' · '), textDirection: result.subtitle.startsWith('@') ? TextDirection.ltr : null, maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: const Icon(Icons.north_east, size: 18),
                      onTap: () => Navigator.pop(context, result)),
                ],
            ]))),
          const Divider(height: 1),
          Padding(padding: const EdgeInsets.all(12), child: EngiText(_results.isNotEmpty
            ? '↑ ↓ Navigate · Enter to open · Esc to close'
            : widget.communityOnly ? (context.isArabic?'ابحث في منشورات المجتمع والأعضاء.':'Search community posts and members.') : 'Search projects, marketplace listings, members and community posts.',
            textAlign: TextAlign.center, style: theme.textTheme.bodySmall)),
        ])),
    ));
  }
}
