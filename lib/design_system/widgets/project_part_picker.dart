import 'package:flutter/material.dart';
import '../../services/hardware_projects_repository.dart';
import '../design_tokens.dart';
import 'engi_product_card.dart';

String projectPartSource(Map<String, dynamic> row) =>
    row['catalogComponentId'] != null ? 'Catalog' : row['marketplaceListingId'] != null ? 'Marketplace' : 'Custom';

String? projectPartKey(Map<String, dynamic> row) {
  if (row['catalogComponentId'] != null) return 'catalog:${row['catalogComponentId']}';
  if (row['marketplaceListingId'] != null) return 'listing:${row['marketplaceListingId']}';
  return null;
}

class ProjectPartPhoto extends StatelessWidget {
  const ProjectPartPhoto({super.key, this.url, this.size = 64});
  final String? url;
  final double size;
  @override
  Widget build(BuildContext context) {
    final placeholder = const Center(child: Icon(Icons.memory, color: EngiColors.accentDark, size: 25));
    return ClipRRect(borderRadius: BorderRadius.circular(9), child: SizedBox(width: size, height: size,
      child: ColoredBox(color: Colors.white, child: url == null ? placeholder : Image.network(url!,
        fit: BoxFit.contain, webHtmlElementStrategy: EngiProductCard.imageStrategy(url!),
        errorBuilder: (_, _, _) => placeholder))));
  }
}

class ProjectPartPicker extends StatefulWidget {
  const ProjectPartPicker({super.key, required this.repository, required this.capacity,
    this.existingKeys = const {}, this.initial});
  final HardwareProjectsRepository repository;
  final int capacity;
  final Set<String> existingKeys;
  final Map<String, dynamic>? initial;
  @override
  State<ProjectPartPicker> createState() => _ProjectPartPickerState();
}

class _ProjectPartPickerState extends State<ProjectPartPicker> {
  final _name = TextEditingController(), _quantity = TextEditingController(text: '1'),
    _notes = TextEditingController(), _search = TextEditingController();
  final _selected = <String, Map<String, dynamic>>{};
  Future<List<Map<String, dynamic>>>? _options;
  String _source = 'Catalog';
  String? _error;
  bool get editing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final row = widget.initial;
    if (row != null) {
      _source = projectPartSource(row);
      _name.text = row['componentName'].toString();
      _quantity.text = row['quantity'].toString();
      _notes.text = (row['notes'] ?? '').toString();
      final key = projectPartKey(row);
      if (key != null) _selected[key] = row;
    }
    if (_source != 'Custom') _options = widget.repository.availableParts();
  }

  @override
  void dispose() {
    for (final c in [_name, _quantity, _notes, _search]) { c.dispose(); }
    super.dispose();
  }

  void _switch(String source) {
    if (source == _source) return;
    setState(() {
      if (editing) _selected.clear();
      _source = source; _search.clear(); _error = null;
      if (source != 'Custom') _options ??= widget.repository.availableParts();
    });
  }

  void _toggle(Map<String, dynamic> row) {
    final key = projectPartKey(row);
    if (key == null || widget.existingKeys.contains(key)) return;
    setState(() {
      _error = null;
      if (_selected.containsKey(key)) { _selected.remove(key); return; }
      if (editing) _selected.clear();
      if (_selected.length >= widget.capacity) {
        _error = 'You have reached the project component limit.';
        return;
      }
      _selected[key] = row;
    });
  }

  void _adjust(int delta) {
    final n = (int.tryParse(_quantity.text) ?? 1) + delta;
    if (n >= 1 && n <= 100000) _quantity.text = '$n';
  }

  void _save() {
    if (_source != 'Custom' && !editing) {
      if (_selected.isEmpty) { setState(() => _error = 'Choose at least one component.'); return; }
      Navigator.pop(context, [
        for (final row in _selected.values) {...row, 'quantity': 1, 'notes': ''},
      ]);
      return;
    }
    final n = int.tryParse(_quantity.text);
    final row = _selected.values.firstOrNull;
    final name = _source == 'Custom' ? _name.text.trim() : (row?['componentName'] ?? '').toString();
    if (n == null || n < 1 || n > 100000 || name.isEmpty || name.length > 160) {
      setState(() => _error = 'Choose a component and a quantity from 1 to 100000.');
      return;
    }
    if (!editing && _source == 'Custom' && _selected.length >= widget.capacity) {
      setState(() => _error = 'Remove a selected component before adding a custom part.');
      return;
    }
    Navigator.pop(context, <Map<String, dynamic>>[
      if (!editing && _source == 'Custom')
        for (final part in _selected.values) {...part, 'quantity': 1, 'notes': ''},
      {if (_source != 'Custom' && row != null) ...row,
        'componentName': name, 'quantity': n, 'notes': _notes.text.trim()},
    ]);
  }

  Widget _quantityFields() => Column(children: [
    TextField(controller: _quantity, keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: 'Quantity',
        prefixIcon: IconButton(tooltip: 'Decrease component quantity', onPressed: () => _adjust(-1), icon: const Icon(Icons.remove)),
        suffixIcon: IconButton(tooltip: 'Increase component quantity', onPressed: () => _adjust(1), icon: const Icon(Icons.add)))),
    const SizedBox(height: 12),
    TextField(controller: _notes, maxLength: 500, decoration: const InputDecoration(labelText: 'Notes (optional)')),
  ]);

  Widget _browse() => FutureBuilder<List<Map<String, dynamic>>>(future: _options, builder: (context, snapshot) {
    if (snapshot.hasError) {
      return Center(child: TextButton(onPressed: () => setState(() => _options = widget.repository.availableParts()),
        child: const Text('Retry parts search')));
    }
    if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
    final rows = snapshot.data!.where((row) => projectPartSource(row) == _source &&
      row['componentName'].toString().toLowerCase().contains(_search.text.trim().toLowerCase())).toList();
    if (rows.isEmpty) return const Center(child: Text('No available components'));
    return ListView.separated(itemCount: rows.length, separatorBuilder: (_, _) => const SizedBox(height: 6),
      itemBuilder: (context, i) {
        final row = rows[i], key = projectPartKey(rows[i]);
        final selected = _selected.containsKey(key), existing = widget.existingKeys.contains(key);
        final scheme = Theme.of(context).colorScheme;
        return Material(color: selected ? EngiColors.accent.withValues(alpha: .11) : scheme.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: selected ? EngiColors.accentDark : scheme.outlineVariant)),
          child: ListTile(
            enabled: !existing, onTap: existing ? null : () => _toggle(row),
            leading: ProjectPartPhoto(url: row['imageUrl'] as String?, size: 48),
            title: Text(row['componentName'].toString(), maxLines: 2, overflow: TextOverflow.ellipsis),
            subtitle: Text(existing ? 'Already in project' : (row['supplier'] ?? _source).toString(),
              maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: Icon(selected || existing ? Icons.check_circle : Icons.add_circle_outline,
              color: selected ? EngiColors.accentDark : scheme.onSurfaceVariant),
          ));
      });
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = _source == 'Custom';
    final compact = MediaQuery.sizeOf(context).height < 650;
    return AlertDialog(
      title: Text(editing ? 'Edit hardware component' : 'Add hardware components'),
      content: SizedBox(width: 720, child: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (source, icon) in [('Catalog', Icons.memory), ('Marketplace', Icons.storefront_outlined), ('Custom', Icons.edit_outlined)])
              ChoiceChip(label: Text(source), avatar: Icon(icon, size: 18), selected: _source == source,
                onSelected: (_) => _switch(source)),
          ]),
          const SizedBox(height: 14),
          if (custom) ...[
            Text('Add a part that is not available in EngiBridge.', style: theme.textTheme.bodySmall),
            if (!editing && _selected.isNotEmpty)
              Text('${_selected.length} linked components will also be added.', style: theme.textTheme.bodySmall),
            const SizedBox(height: 10),
            TextField(controller: _name, maxLength: 160, decoration: const InputDecoration(labelText: 'Component name')),
            _quantityFields(),
          ] else ...[
            TextField(controller: _search, onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search available parts')),
            const SizedBox(height: 8),
            Text(editing ? 'Choose one component' : '${_selected.length} selected · choose up to ${widget.capacity}',
              style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            SizedBox(height: compact ? 150 : 260, child: _browse()),
            if (editing) ...[const SizedBox(height: 12), _quantityFields()],
          ],
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 8),
            child: Text(_error!, style: TextStyle(color: theme.colorScheme.error))),
        ],
      ))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _save, style: FilledButton.styleFrom(
          backgroundColor: EngiColors.accentDark, foregroundColor: Colors.white),
          child: Text(custom || editing ? 'Save component' : 'Add selected (${_selected.length})')),
      ],
    );
  }
}
