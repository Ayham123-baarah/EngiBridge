import 'package:flutter/material.dart';

import '../services/auth_session.dart';

/// NestJS-backed account and component management console.
class NestAdministrationScreen extends StatefulWidget {
  const NestAdministrationScreen({super.key});

  @override
  State<NestAdministrationScreen> createState() => _NestAdministrationScreenState();
}

class _NestAdministrationScreenState extends State<NestAdministrationScreen> {
  bool _loading = false;
  String? _error;
  int _tab = 0;
  String _search = '';
  List<Map<String, dynamic>> _users = [];
  List<Map<String, dynamic>> _components = [];
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _subcategories = [];
  List<Map<String, dynamic>> _pendingListings = [];

  bool get _owner => authSession.user?.role == 'OWNER';

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() { _loading = true; _error = null; });
    try {
      final users = await authSession.authorizedRequest('GET', '/users');
      final pending = await authSession.authorizedRequest('GET', '/marketplace/pending');
      final catalogApi = AuthApi();
      try {
        final catalog = await Future.wait([
          catalogApi.request('GET', '/catalog/categories'),
          catalogApi.request('GET', '/catalog/subcategories'),
          catalogApi.request('GET', '/catalog/components'),
        ]);
        if (!mounted) return;
        setState(() {
          _users = _parseList(users);
          _pendingListings = _parseList(pending);
          _categories = _parseList(catalog[0]);
          _subcategories = _parseList(catalog[1]);
          _components = _parseList(catalog[2]);
        });
      } finally {
        catalogApi.close();
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Map<String, dynamic>> _parseList(Map<String, dynamic> payload) {
    final rows = payload['items'];
    if (rows is List) {
      return rows.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    throw const FormatException('Unexpected API response');
  }

  Future<void> _act(String method, String url, Map<String, dynamic> body) async {
    try {
      await authSession.authorizedRequest(method, url, body: body);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Changes saved')),
      );
      await _reload();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  Future<void> _changeRole(Map<String, dynamic> user, String role) async {
    if (!_owner || user['role'] == 'OWNER' || user['id'] == authSession.user?.id) return;
    await _act('PATCH', '/users/${user['id']}/role', {'role': role});
  }

  Future<void> _changeStatus(Map<String, dynamic> user) async {
    if (user['role'] == 'OWNER' || user['id'] == authSession.user?.id) return;
    if (!_owner && user['role'] != 'USER') return;
    final next = user['status'] == 'ACTIVE' ? 'SUSPENDED' : 'ACTIVE';
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(next == 'SUSPENDED' ? 'Suspend account?' : 'Activate account?'),
        content: Text('${user['email']} — ${next == 'SUSPENDED' ? 'Existing JWTs will be rejected' : 'The account will be active again'}.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Confirm')),
        ],
      ),
    );
    if (confirm == true) {
      await _act('PATCH', '/users/${user['id']}/status', {'status': next});
    }
  }

  Future<void> _createCategory({bool sub = false}) async {
    final name = TextEditingController();
    int? categoryId = _categories.isEmpty ? null : _categories.first['id'] as int?;
    final data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(sub ? 'New subcategory' : 'New category'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
              if (sub) DropdownButtonFormField<int>(
                initialValue: categoryId,
                items: _categories.map((c) => DropdownMenuItem<int>(
                  value: c['id'] as int, child: Text('${c['name']}'),
                )).toList(),
                onChanged: (v) => setDialogState(() => categoryId = v),
                decoration: const InputDecoration(labelText: 'Category'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            FilledButton(
              onPressed: () => Navigator.pop(context, {
                'name': name.text.trim(),
                if (sub) 'categoryId': categoryId,
              }),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    if (data != null) {
      await _act('POST', sub ? '/catalog/subcategories' : '/catalog/categories', data);
    }
  }

  Future<void> _renameGroup(Map<String, dynamic> row, {required bool sub}) async {
    final text = TextEditingController(text: '${row['name']}');
    final result = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(sub ? 'Rename subcategory' : 'Rename category'),
        content: TextField(
          controller: text,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context),
            child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, text.text.trim()),
            child: const Text('Save')),
        ],
      ),
    );
    text.dispose();
    if (result == null || result.isEmpty) return;
    await _act('PATCH', '/catalog/${sub ? 'subcategories' : 'categories'}/${row['id']}',
      {'name': result});
  }

  Future<void> _deleteGroup(Map<String, dynamic> row, {required bool sub}) async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Delete ${sub ? 'subcategory' : 'category'}?'),
        content: Text('You cannot delete ${row['name']} while it has linked items.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete')),
        ],
      ),
    );
    if (accepted != true) return;
    try {
      await authSession.authorizedRequest('DELETE',
        '/catalog/${sub ? 'subcategories' : 'categories'}/${row['id']}');
      await _reload();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _editComponent([Map<String, dynamic>? value]) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _ComponentEditor(
        initial: value, categories: _categories, subcategories: _subcategories,
      ),
    );
    if (result == null) return;
    if (value == null) {
      await _act('POST', '/catalog/components', result);
    } else {
      await _act('PATCH', '/catalog/components/${Uri.encodeComponent(value['id'].toString())}', result);
    }
  }

  Future<void> _deleteComponent(Map<String, dynamic> item) async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete component?'),
        content: Text('${item['name']} will be deleted from the new catalog.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (accepted != true) return;
    try {
      await authSession.authorizedRequest(
        'DELETE', '/catalog/components/${Uri.encodeComponent(item['id'].toString())}',
      );
      await _reload();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Widget _usersView() {
    final matches = _users.where((u) =>
      '${u['name']} ${u['email']}'.toLowerCase().contains(_search.toLowerCase())).toList();
    return Column(
      children: [
        TextField(
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search), hintText: 'Search users by name or email',
          ),
          onChanged: (s) => setState(() => _search = s),
        ),
        const SizedBox(height: 12),
        for (final user in matches)
          Card(child: Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(spacing: 14, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(width: 290, child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${user['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    SelectableText('${user['email']}'),
                    Text('${user['status']}', style: const TextStyle(fontSize: 12)),
                  ],
                )),
                if (_owner && user['role'] != 'OWNER' && user['id'] != authSession.user?.id)
                  DropdownButton<String>(
                    value: user['role'] as String,
                    items: const [
                      DropdownMenuItem(value: 'USER', child: Text('USER')),
                      DropdownMenuItem(value: 'ADMIN', child: Text('ADMIN')),
                    ],
                    onChanged: (role) {
                      if (role != null) _changeRole(user, role);
                    },
                  )
                else
                  Text('Role: ${user['role']}'),
                if (user['role'] != 'OWNER' && user['id'] != authSession.user?.id &&
                    (_owner || user['role'] == 'USER'))
                  OutlinedButton.icon(
                    onPressed: () => _changeStatus(user),
                    icon: Icon(user['status'] == 'ACTIVE'
                        ? Icons.person_off_outlined : Icons.check_circle_outline),
                    label: Text(user['status'] == 'ACTIVE' ? 'Suspend' : 'Activate'),
                  ),
              ],
            ),
          )),
      ],
    );
  }

  Future<void> _reviewListing(Map<String, dynamic> item, bool approve) async {
    final reason = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(approve ? 'Approve this listing?' : 'Reject this listing?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${item['title']}'),
            if (!approve)
              TextField(
                controller: reason,
                maxLength: 1000,
                decoration: const InputDecoration(
                  labelText: 'Reason for rejection (required)',
                ),
              ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true),
            child: Text(approve ? 'Approve' : 'Reject')),
        ],
      ),
    );
    final rejectionReason = reason.text.trim();
    reason.dispose();
    if (confirmed != true) return;
    if (!approve && rejectionReason.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('A rejection reason is required')),
        );
      }
      return;
    }
    await _act('PATCH', '/marketplace/${item['id']}/review', {
      'status': approve ? 'APPROVED' : 'REJECTED',
      if (!approve) 'rejectionReason': rejectionReason,
    });
  }

  Widget _reviewView() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Pending listings: ${_pendingListings.length}',
        style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 12),
      if (_pendingListings.isEmpty)
        const Text('No pending listings.'),
      for (final item in _pendingListings)
        Card(child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${item['title']}', style: const TextStyle(fontWeight: FontWeight.bold)),
              Text('${item['description']}'),
              Text('₪${item['priceIls']} · Quantity: ${item['quantityAvailable']} · ${item['itemCondition']}'),
              const SizedBox(height: 10),
              Wrap(spacing: 8, children: [
                FilledButton(onPressed: () => _reviewListing(item, true),
                  child: const Text('Approve')),
                OutlinedButton(onPressed: () => _reviewListing(item, false),
                  child: const Text('Reject')),
              ]),
            ],
          ),
        )),
    ],
  );

  Widget _catalogView() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(spacing: 8, runSpacing: 8, children: [
        OutlinedButton.icon(
          onPressed: () => _createCategory(),
          icon: const Icon(Icons.create_new_folder_outlined),
          label: const Text('Add category'),
        ),
        OutlinedButton.icon(
          onPressed: _categories.isEmpty ? null : () => _createCategory(sub: true),
          icon: const Icon(Icons.folder_open),
          label: const Text('Add subcategory'),
        ),
        FilledButton.icon(
          onPressed: () => _editComponent(),
          icon: const Icon(Icons.add), label: const Text('Add component'),
        ),
      ]),
      const SizedBox(height: 14),
      Text('Categories: ${_categories.length} · Subcategories: ${_subcategories.length} · Components: ${_components.length}'),
      const SizedBox(height: 10),
      for (final category in _categories)
        ExpansionTile(
          title: Text('${category['name']}'),
          trailing: Wrap(children: [
            IconButton(tooltip: 'Rename category',
              onPressed: () => _renameGroup(category, sub: false),
              icon: const Icon(Icons.edit_outlined)),
            IconButton(tooltip: 'Delete category',
              onPressed: () => _deleteGroup(category, sub: false),
              icon: const Icon(Icons.delete_outline)),
          ]),
          children: [
            for (final subcategory in _subcategories.where((s) =>
                s['categoryId'] == category['id']))
              ListTile(
                title: Text('${subcategory['name']}'),
                leading: const Icon(Icons.subdirectory_arrow_right),
                trailing: Wrap(children: [
                  IconButton(tooltip: 'Rename subcategory',
                    onPressed: () => _renameGroup(subcategory, sub: true),
                    icon: const Icon(Icons.edit_outlined)),
                  IconButton(tooltip: 'Delete subcategory',
                    onPressed: () => _deleteGroup(subcategory, sub: true),
                    icon: const Icon(Icons.delete_outline)),
                ]),
              ),
          ],
        ),
      const Divider(),
      for (final item in _components)
        Card(child: ListTile(
          title: Text('${item['name']}'),
          subtitle: Text('ID: ${item['id']} · ${item['supplierName'] ?? ''} · ₪${item['priceNis'] ?? '—'}'),
          trailing: Wrap(children: [
            IconButton(
              tooltip: 'Edit component',
              onPressed: () => _editComponent(item),
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: 'Delete component',
              onPressed: () => _deleteComponent(item),
              icon: const Icon(Icons.delete_outline),
            ),
          ]),
        )),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('EngiBridge Administration')),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Users'), icon: Icon(Icons.people_outline)),
                ButtonSegment(value: 1, label: Text('Components'), icon: Icon(Icons.memory)),
                ButtonSegment(value: 2, label: Text('Review'), icon: Icon(Icons.fact_check_outlined)),
              ],
              selected: {_tab},
              onSelectionChanged: (choice) => setState(() => _tab = choice.first),
            ),
            if (_loading) const LinearProgressIndicator(),
            if (_error != null) Padding(
              padding: const EdgeInsets.all(16),
              child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
            const SizedBox(height: 16),
            if (!_loading) switch (_tab) {
              0 => _usersView(),
              1 => _catalogView(),
              _ => _reviewView(),
            },
            if (_error != null) TextButton(onPressed: _reload, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}

class _ComponentEditor extends StatefulWidget {
  const _ComponentEditor({
    required this.initial,
    required this.categories,
    required this.subcategories,
  });
  final Map<String, dynamic>? initial;
  final List<Map<String, dynamic>> categories;
  final List<Map<String, dynamic>> subcategories;

  @override
  State<_ComponentEditor> createState() => _ComponentEditorState();
}

class _ComponentEditorState extends State<_ComponentEditor> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController id;
  late final TextEditingController name;
  late final TextEditingController description;
  late final TextEditingController price;
  late final TextEditingController imageUrl;
  late final TextEditingController supplierName;
  late final TextEditingController supplierProductUrl;
  int? categoryId;
  int? subcategoryId;
  bool featured = false;

  @override
  void initState() {
    super.initState();
    final v = widget.initial ?? {};
    id = TextEditingController(text: '${v['id'] ?? ''}');
    name = TextEditingController(text: '${v['name'] ?? ''}');
    description = TextEditingController(text: '${v['description'] ?? ''}');
    price = TextEditingController(text: '${v['priceNis'] ?? ''}');
    imageUrl = TextEditingController(text: '${v['imageUrl'] ?? ''}');
    supplierName = TextEditingController(text: '${v['supplierName'] ?? ''}');
    supplierProductUrl = TextEditingController(text: '${v['supplierProductUrl'] ?? ''}');
    categoryId = v['categoryId'] as int?;
    subcategoryId = v['subcategoryId'] as int?;
    featured = v['featured'] == true;
  }

  @override
  void dispose() {
    for (final controller in [id, name, description, price, imageUrl, supplierName, supplierProductUrl]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final data = <String, dynamic>{
      if (widget.initial == null) 'id': id.text.trim(),
      'name': name.text.trim(),
      'description': description.text.trim(),
      'priceNis': price.text.trim().isEmpty ? null : num.parse(price.text.trim()),
      if (widget.initial == null || imageUrl.text.trim() != '${widget.initial?['imageUrl'] ?? ''}')
        'imageUrl': imageUrl.text.trim().isEmpty ? null : imageUrl.text.trim(),
      'supplierName': supplierName.text.trim(),
      'supplierProductUrl': supplierProductUrl.text.trim().isEmpty ? null : supplierProductUrl.text.trim(),
      'categoryId': categoryId,
      'subcategoryId': subcategoryId,
      'featured': featured,
    };
    Navigator.pop(context, data);
  }

  String? _validHttps(String? text) {
    if (text == null || text.trim().isEmpty) return null;
    if (Uri.tryParse(text.trim())?.scheme != 'https') return 'Use an HTTPS URL';
    return null;
  }

  String? _validImage(String? text) {
    if (text == null || text.trim().isEmpty) return null;
    if (text.trim() == '${widget.initial?['imageUrl'] ?? ''}') return null;
    if (RegExp(r'^/media/catalog/[a-f0-9]{64}\.(webp|png|jpg|jpeg|gif)
    content: SizedBox(
      width: 520,
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (widget.initial == null) TextFormField(
              controller: id, decoration: const InputDecoration(labelText: 'Component ID'),
              validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
            ),
            TextFormField(
              controller: name, decoration: const InputDecoration(labelText: 'Name'),
              validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
            ),
            TextFormField(controller: description, maxLines: 2,
              decoration: const InputDecoration(labelText: 'Description')),
            TextFormField(controller: price, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Price (NIS)'),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return null;
                final n = num.tryParse(v);
                if (n == null || n < 0 || n > 9999999999.99) return 'Invalid price';
                return null;
              }),
            TextFormField(controller: imageUrl,
              decoration: const InputDecoration(labelText: 'Image HTTPS URL or local media path'),
              validator: _validImage),
            TextFormField(controller: supplierName,
              decoration: const InputDecoration(labelText: 'Supplier name')),
            TextFormField(controller: supplierProductUrl,
              decoration: const InputDecoration(labelText: 'Supplier HTTPS URL'),
              validator: _validHttps),
            DropdownButtonFormField<int>(
              initialValue: categoryId,
              decoration: const InputDecoration(labelText: 'Category'),
              items: [
                const DropdownMenuItem<int>(value: null, child: Text('Uncategorized')),
                ...widget.categories.map((c) => DropdownMenuItem<int>(
                  value: c['id'] as int, child: Text('${c['name']}'))),
              ],
              onChanged: (v) => setState(() { categoryId = v; subcategoryId = null; }),
            ),
            DropdownButtonFormField<int>(
              key: ValueKey(categoryId),
              initialValue: subcategoryId,
              decoration: const InputDecoration(labelText: 'Subcategory'),
              items: [
                const DropdownMenuItem<int>(value: null, child: Text('None')),
                ...widget.subcategories.where((s) => s['categoryId'] == categoryId).map((s) =>
                  DropdownMenuItem<int>(value: s['id'] as int, child: Text('${s['name']}'))),
              ],
              onChanged: (v) => setState(() => subcategoryId = v),
            ),
            SwitchListTile(
              title: const Text('Featured'),
              value: featured,
              onChanged: (v) => setState(() => featured = v),
            ),
          ]),
        ),
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(onPressed: _save, child: const Text('Save')),
    ],
  );
}
).hasMatch(text.trim())) return null;
    return _validHttps(text);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.initial == null ? 'Add component' : 'Edit component'),
    content: SizedBox(
      width: 520,
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (widget.initial == null) TextFormField(
              controller: id, decoration: const InputDecoration(labelText: 'Component ID'),
              validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
            ),
            TextFormField(
              controller: name, decoration: const InputDecoration(labelText: 'Name'),
              validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
            ),
            TextFormField(controller: description, maxLines: 2,
              decoration: const InputDecoration(labelText: 'Description')),
            TextFormField(controller: price, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Price (NIS)'),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return null;
                final n = num.tryParse(v);
                if (n == null || n < 0 || n > 9999999999.99) return 'Invalid price';
                return null;
              }),
            TextFormField(controller: imageUrl,
              decoration: const InputDecoration(labelText: 'Image HTTPS URL'),
              validator: _validHttps),
            TextFormField(controller: supplierName,
              decoration: const InputDecoration(labelText: 'Supplier name')),
            TextFormField(controller: supplierProductUrl,
              decoration: const InputDecoration(labelText: 'Supplier HTTPS URL'),
              validator: _validHttps),
            DropdownButtonFormField<int>(
              initialValue: categoryId,
              decoration: const InputDecoration(labelText: 'Category'),
              items: [
                const DropdownMenuItem<int>(value: null, child: Text('Uncategorized')),
                ...widget.categories.map((c) => DropdownMenuItem<int>(
                  value: c['id'] as int, child: Text('${c['name']}'))),
              ],
              onChanged: (v) => setState(() { categoryId = v; subcategoryId = null; }),
            ),
            DropdownButtonFormField<int>(
              key: ValueKey(categoryId),
              initialValue: subcategoryId,
              decoration: const InputDecoration(labelText: 'Subcategory'),
              items: [
                const DropdownMenuItem<int>(value: null, child: Text('None')),
                ...widget.subcategories.where((s) => s['categoryId'] == categoryId).map((s) =>
                  DropdownMenuItem<int>(value: s['id'] as int, child: Text('${s['name']}'))),
              ],
              onChanged: (v) => setState(() => subcategoryId = v),
            ),
            SwitchListTile(
              title: const Text('Featured'),
              value: featured,
              onChanged: (v) => setState(() => featured = v),
            ),
          ]),
        ),
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(onPressed: _save, child: const Text('Save')),
    ],
  );
}
