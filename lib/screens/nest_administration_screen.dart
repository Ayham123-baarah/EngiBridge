import 'admin_section_widgets.dart';
import 'admin_community_reports.dart';
import 'admin_dashboard_overview.dart';
import 'admin_users_view.dart';
import 'admin_orders_view.dart';
import '../l10n/engi_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../design_system/design_tokens.dart';
import '../design_system/widgets/engi_page_scroll.dart';
import '../design_system/widgets/engi_brand.dart';
import '../design_system/widgets/engi_product_card.dart';
import 'public_profile_screen.dart';
import 'admin_project_reviews.dart';
import '../models/profile_identity.dart';
import '../design_system/widgets/profile_identity_header.dart';

import '../services/auth_session.dart';
import '../widgets/delete_account_dialog.dart';
import '../design_system/widgets/private_listing_photo.dart';

/// NestJS-backed account and component management console.
class NestAdministrationScreen extends StatefulWidget {
  const NestAdministrationScreen({super.key});

  @override
  State<NestAdministrationScreen> createState() => _NestAdministrationScreenState();
}

class _NestAdministrationScreenState extends State<NestAdministrationScreen> {
  bool _loading = false;
  Map<String, dynamic>? _dashboard;
  bool _dashboardFailed = false;
  bool _collapsed = false;
  int _days = 30;
  String? _error;
  int _tab = 0, _reportRevision = 0, _projectReviewRevision = 0, _ordersRevision = 0;
  String _search = '';
  String _role = 'All roles', _status = 'All statuses';
  String _verification = 'All verification statuses', _userSort = 'Newest first';
  int? _category;
  int _page = 0, _auditPage = 0;
  bool _busy = false, _reviewHistory = false, _hasMore = false;
  List<Map<String, dynamic>> _audit = [];
  final _searchController = TextEditingController();
  final _navigationScroll = ScrollController();
  final _auditSearch = TextEditingController();
  String _auditAction = '', _auditActor = '';
  DateTimeRange? _auditRange;
  Map<int, int> _categoryCounts = {}, _subcategoryCounts = {};
  static const _actionNames = {
    'listing.approved': 'Listing approved', 'listing.rejected': 'Listing rejected',
    'project.approved': 'Project approved', 'project.rejected': 'Project rejected', 'project.archived': 'Project archived', 'project.restored': 'Project restored',
    'project.report.hidden': 'Project hidden after report',
    'listing.report.restored': 'Listing restored',
    'listing.report.hidden': 'Listing hidden after report',
    'user.role': 'User role changed', 'user.status': 'Account status changed',
    'order.cancelled': 'Order cancelled by administration',
    'user.deleted': 'Account deleted', 'user.self_deleted': 'Account self-deleted',
    'category.created': 'Category created', 'category.updated': 'Category updated',
    'category.deleted': 'Category deleted', 'subcategory.created': 'Subcategory created',
    'subcategory.updated': 'Subcategory updated', 'subcategory.deleted': 'Subcategory deleted',
    'component.created': 'Component created', 'component.updated': 'Component updated',
    'component.deleted': 'Component deleted',
  };
  String _actionName(Object? value) {
    final code = value?.toString() ?? '';
    if (_actionNames.containsKey(code)) { return _actionNames[code]!; }
    final words = code.split(RegExp(r'[._-]+')).where((word) => word.isNotEmpty).join(' ');
    return words.isEmpty ? 'Administrative activity' : '${words[0].toUpperCase()}${words.substring(1)}';
  }

  IconData _activityIcon(Object? value) {
    final code = value?.toString() ?? '';
    if (code.contains('hidden')) { return Icons.visibility_off_outlined; }
    if (code.contains('restored')) { return Icons.restore; }
    if (code.contains('approved')) { return Icons.check_circle_outline; }
    if (code.contains('rejected')) { return Icons.cancel_outlined; }
    if (code.contains('deleted')) { return Icons.delete_outline; }
    if (code.startsWith('user.')) { return Icons.manage_accounts_outlined; }
    if (code.startsWith('component.')) { return Icons.memory; }
    if (code.startsWith('project.')) { return Icons.folder_outlined; }
    if (code.startsWith('listing.')) { return Icons.storefront_outlined; }
    return Icons.history;
  }
  String _auditPath() {
    final range = _auditRange;
    final params = <String, String>{
      'page': '$_auditPage',
      if (_reviewHistory) 'kind': 'review',
      if (_auditSearch.text.trim().isNotEmpty) 'q': _auditSearch.text.trim(),
      if (_auditAction.isNotEmpty) 'action': _auditAction,
      if (_auditActor.isNotEmpty) 'actor': _auditActor,
      if (range != null) 'from': range.start.toUtc().toIso8601String(),
      if (range != null) 'to': DateTime(range.end.year, range.end.month, range.end.day + 1).toUtc().toIso8601String(),
    };
    return Uri(path: '/administration/audit', queryParameters: params).toString();
  }
  void _resetAudit() {
    _auditSearch.clear(); _auditAction = ''; _auditActor = ''; _auditRange = null; _auditPage = 0;
  }
  Map<int, int> _counts(Object? value) => {
    for (final row in (value as List? ?? const []))
      row['id'] as int: row['_count']['listings'] as int,
  };

  final _imageApi = AuthApi();

  @override
  void dispose() {
    _searchController.dispose();
    _navigationScroll.dispose();
    _auditSearch.dispose();
    _imageApi.close();
    super.dispose();
  }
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
    if (_loading) return;
    setState(() { _loading = true; _error = null; });
    try {
      final dashboardRequest = _loadDashboard();
      final secured = await Future.wait([
        authSession.authorizedRequest('GET', '/users'),
        authSession.authorizedRequest('GET', '/marketplace/pending'),
        authSession.authorizedRequest('GET', _auditPath()),
        authSession.authorizedRequest('GET', '/administration/taxonomy-counts'),
      ]);
      final users = secured[0], pending = secured[1];
      final catalogApi = AuthApi();
      try {
        final catalog = await Future.wait([
          catalogApi.request('GET', '/catalog/categories'),
          catalogApi.request('GET', '/catalog/subcategories'),
          catalogApi.request('GET', '/catalog/components'),
        ]);
        if (!mounted) return;
        setState(() {
          _audit = _parseList(secured[2]);
          _categoryCounts = _counts(secured[3]['categories']);
          _subcategoryCounts = _counts(secured[3]['subcategories']);
          _hasMore = secured[2]['hasMore'] == true;
          _users = _parseList(users);
          _pendingListings = _parseList(pending);
          _categories = _parseList(catalog[0]);
          _subcategories = _parseList(catalog[1]);
          _components = _parseList(catalog[2]);
        });
      } finally {
        catalogApi.close();
      }
      await dashboardRequest;
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadDashboard() async {
    try {
      final result = await authSession.authorizedRequest('GET', '/administration/overview');
      if (mounted) setState(() { _dashboard = result; _dashboardFailed = false; });
    } catch (_) {
      if (mounted) setState(() => _dashboardFailed = true);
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
    if (_busy || _loading) return;
    setState(() => _busy = true);
    try {
      await authSession.authorizedRequest(method, url, body: body);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: EngiText('Changes saved')),
      );
      await _reload();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteUser(Map<String, dynamic> user) async {
    if (!_owner || _busy || _loading || user['role'] == 'OWNER' || user['id'] == authSession.user?.id) return;
    final password = await confirmAccountDeletion(context,
      email: '${user['email']}', administrative: true);
    if (!mounted || password == null || _busy || _loading) return;
    setState(() => _busy = true);
    try {
      final pending = await authSession.deleteAccount(password, targetId: '${user['id']}');
      if (!mounted) return;
      setState(() {
        _users.removeWhere((row) => row['id'] == user['id']);
        if (_auditActor == user['id']) _auditActor = '';
        _page = 0;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        pending == 0 ? 'Account permanently deleted' : 'Account deleted; some image files need cleanup.')));
      await _reload();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeRole(Map<String, dynamic> user, String role) async {
    if (!_owner || user['role'] == 'OWNER' || user['id'] == authSession.user?.id) return;
    if (role == user['role']) return;
    final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const EngiText('Change account role?'), content: Text('${user['name']} → $role'),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const EngiText('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const EngiText('Confirm'))],
    ));
    if (ok == true && mounted) await _act('PATCH', '/users/${user['id']}/role', {'role': role});
  }

  Future<void> _changeStatus(Map<String, dynamic> user) async {
    if (user['role'] == 'OWNER' || user['id'] == authSession.user?.id) return;
    if (!_owner && user['role'] != 'USER') return;
    final next = user['status'] == 'ACTIVE' ? 'SUSPENDED' : 'ACTIVE';
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: EngiText(next == 'SUSPENDED' ? 'Suspend account?' : 'Activate account?'),
        content: Text('${user['email']} — ${next == 'SUSPENDED' ? 'Existing JWTs will be rejected' : 'The account will be active again'}.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const EngiText('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const EngiText('Confirm')),
        ],
      ),
    );
    if (confirm == true && mounted) {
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
          title: EngiText(sub ? 'New subcategory' : 'New category'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
              if (sub) DropdownButtonFormField<int>(
                initialValue: categoryId,
                items: _categories.map((c) => DropdownMenuItem<int>(
                  value: c['id'] as int, child: EngiText('${c['name']}'),
                )).toList(),
                onChanged: (v) => setDialogState(() => categoryId = v),
                decoration: const InputDecoration(labelText: 'Category'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const EngiText('Cancel')),
            FilledButton(
              onPressed: () => Navigator.pop(context, {
                'name': name.text.trim(),
                if (sub) 'categoryId': categoryId,
              }),
              child: const EngiText('Save'),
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
        title: EngiText(sub ? 'Rename subcategory' : 'Rename category'),
        content: TextField(
          controller: text,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context),
            child: const EngiText('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, text.text.trim()),
            child: const EngiText('Save')),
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
            child: const EngiText('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true),
            child: const EngiText('Delete')),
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
        title: const EngiText('Delete component?'),
        content: Text('${item['name']} will be deleted from the new catalog.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const EngiText('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const EngiText('Delete')),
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

  static const _titles = ['Overview', 'Users', 'Components', 'Categories', 'Subcategories', 'Listing reviews', 'Audit log', 'Reports Center', 'Project reviews', 'Analytics', 'Orders'];
  static const _icons = [Icons.dashboard_outlined, Icons.people_outline, Icons.memory,
    Icons.category_outlined, Icons.account_tree_outlined, Icons.fact_check_outlined, Icons.history, Icons.flag_outlined, Icons.precision_manufacturing_outlined, Icons.bar_chart_rounded, Icons.shopping_bag_outlined];

  void _navigate(int index) {
    if (_busy || _loading) return;
    setState(() {
      _tab = index; _search = ''; _searchController.clear(); _category = null; _page = 0;
      _role = 'All roles'; _status = 'All statuses';
      _verification = 'All verification statuses'; _userSort = 'Newest first'; _resetAudit(); _reviewHistory = false;
    });
    if (index == 0 || index == 6 || index == 5 || index == 9) _reload();
  }

  Widget _panel(Widget child) => AdminSurface(child: child);

  Widget _searchBox(String hint) => TextField(controller: _searchController,
    decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: context.tr(hint),
      suffixIcon: IconButton(tooltip: 'Clear search', icon: const Icon(Icons.close),
        onPressed: () { _searchController.clear(); setState(() { _search = ''; _page = 0; }); })),
    onChanged: (s) => setState(() { _search = s; _page = 0; }));

  bool _matches(Iterable<Object?> fields) =>
    fields.join(' ').toLowerCase().contains(_search.trim().toLowerCase());

  String _categoryName(Object? id) => _categories.where((c) => c['id'] == id)
    .map((c) => '${c['name']}').firstOrNull ?? 'Uncategorized';

  String _date(Object? value) {
    final date = DateTime.tryParse('$value')?.toLocal();
    if (date == null) return '—';
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  String _dateTime(Object? value) {
    final date = DateTime.tryParse('$value')?.toLocal();
    if (date == null) return '—';
    return '${_date(value)} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  Widget _statusTag(String label, Color color) => DecoratedBox(
    decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(6)),
    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      child: EngiText(label, style: TextStyle(color: color, fontWeight: FontWeight.w600))),
  );

  Widget _categoryFilter() => AdminFilter(child: DropdownButton<int>(value: _category,
    hint: const EngiText('All categories'), items: [
      const DropdownMenuItem<int>(value: null, child: EngiText('All categories')),
      for (final c in _categories) DropdownMenuItem<int>(value: c['id'] as int, child: EngiText('${c['name']}')),
    ], onChanged: (v) => setState(() { _category = v; _page = 0; })));

  Widget _table(List<String> headers, List<DataRow> rows) =>
    LayoutBuilder(builder: (context, area) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ConstrainedBox(constraints: BoxConstraints(minWidth: area.maxWidth),
        child: DataTable(horizontalMargin: 12, columnSpacing: 20,
          dataRowMinHeight: 58, dataRowMaxHeight: 68, headingRowHeight: 42,
          headingRowColor: WidgetStatePropertyAll(adminAccent(context).withValues(alpha: .06)),
          dataRowColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.hovered)
            ? adminAccent(context).withValues(alpha: .06) : null),
          columns: headers.map((s) => DataColumn(label: EngiText(s, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)))).toList(),
          rows: rows))));

  List<Map<String, dynamic>> _slice(List<Map<String, dynamic>> rows) =>
    rows.skip(_page * 15).take(15).toList();

  Widget _pagination(int total) => Row(mainAxisAlignment: MainAxisAlignment.end, children: [
    Text(context.isArabic ? 'عدد النتائج: $total' : '$total results'),
    IconButton(tooltip: 'Previous page', onPressed: _page > 0 ? () => setState(() => _page--) : null, icon: const Icon(Icons.chevron_left)),
    Text(context.isArabic ? 'الصفحة ${_page + 1}' : 'Page ${_page + 1}'),
    IconButton(tooltip: 'Next page', onPressed: (_page + 1) * 15 < total ? () => setState(() => _page++) : null, icon: const Icon(Icons.chevron_right)),
  ]);

  bool _canManageRole(Map<String, dynamic> user) =>
      _owner && user['role'] != 'OWNER' && user['id'] != authSession.user?.id;

  bool _canManageStatus(Map<String, dynamic> user) =>
      user['role'] != 'OWNER' && user['id'] != authSession.user?.id &&
      (_owner || user['role'] == 'USER');

  Future<void> _openUserDetails(Map<String, dynamic> user) async {
    final action = await showDialog<String>(context: context, builder: (_) =>
      AdminUserDetailsDialog(
        user: user,
        load: () => authSession.authorizedRequest('GET', '/users/${user['id']}/details'),
        canChangeRole: _canManageRole(user), canChangeStatus: _canManageStatus(user),
        actionName: _actionName,
      ));
    if (!mounted || action == null) { return; }
    await _userAction(user, action);
  }

  Future<void> _userAction(Map<String, dynamic> user, String action) async {
    if (_busy || _loading) { return; }
    switch (action) {
      case 'details': await _openUserDetails(user); break;
      case 'profile':
        await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => PublicProfileScreen(userId: '${user['id']}')));
        break;
      case 'role-user': await _changeRole(user, 'USER'); break;
      case 'role-admin': await _changeRole(user, 'ADMIN'); break;
      case 'status': await _changeStatus(user); break;
      case 'delete': await _deleteUser(user); break;
    }
  }

  Widget _usersView() {
    final matches = filterAdminUsers(_users, search: _search, role: _role,
      status: _status, verification: _verification, sort: _userSort);
    final page = matches.isEmpty ? 0 : _page.clamp(0, (matches.length-1)~/15).toInt();
    return AdminUsersView(
      users: _users, rows: matches.skip(page*15).take(15).toList(),
      total: matches.length, page: page, searchController: _searchController,
      role: _role, status: _status, verification: _verification, sort: _userSort,
      onSearch: (value) => setState(() { _search=value; _page=0; }),
      onRole: (value) => setState(() { _role=value; _page=0; }),
      onStatus: (value) => setState(() { _status=value; _page=0; }),
      onVerification: (value) => setState(() { _verification=value; _page=0; }),
      onSort: (value) => setState(() { _userSort=value; _page=0; }),
      onPage: (value) => setState(() => _page=value),
      canChangeRole: _canManageRole, canChangeStatus: _canManageStatus,
      onAction: _userAction,
      onReset: () => setState(() {
        _searchController.clear(); _search=''; _role='All roles'; _status='All statuses';
        _verification='All verification statuses'; _userSort='Newest first'; _page=0;
      }),
    );
  }

  Future<void> _reviewListing(Map<String, dynamic> item, bool approve) async {
    final reason = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: EngiText(approve ? 'Approve this listing?' : 'Reject this listing?'),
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
            child: const EngiText('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true),
            child: EngiText(approve ? 'Approve' : 'Reject')),
        ],
      ),
    );
    final rejectionReason = reason.text.trim();
    reason.dispose();
    if (confirmed != true) return;
    if (!approve && rejectionReason.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: EngiText('A rejection reason is required')),
        );
      }
      return;
    }
    await _act('PATCH', '/marketplace/${item['id']}/review', {
      'status': approve ? 'APPROVED' : 'REJECTED',
      'revision': item['revision'],
      if (!approve) 'rejectionReason': rejectionReason,
    });
  }

  Widget _reviewView() {
    final matches = _pendingListings.where((item) => _matches([item['title'], item['description'],
      _categoryName(item['categoryId']), (item['seller'] as Map?)?['name']])).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AdminStats(items: [
        AdminStat('Pending listings', _pendingListings.length, Icons.fact_check_outlined, onTap: () => setState(() { _reviewHistory = false; _resetAudit(); })),
        AdminStat('Available listings', _count('listings'), Icons.storefront_outlined),
        AdminStat('Matching listings', matches.length, Icons.filter_alt_outlined),
        AdminStat('Reported content', _count('reports'), Icons.flag_outlined, onTap: () => _navigate(7)),
      ]),
      const SizedBox(height: 16),
      AdminSection(title: 'Listing moderation', description: 'Review student listings before publication.',   children: [
      Wrap(spacing: 12, children: [
        ChoiceChip(label: Text('${context.tr('Pending')} (${_pendingListings.length})'), selected: !_reviewHistory,
          onSelected: (_) => setState(() { _reviewHistory = false; _resetAudit(); })),
        ChoiceChip(label: const EngiText('Decision history'), selected: _reviewHistory,
          onSelected: (_) { setState(() { _reviewHistory = true; _resetAudit(); }); _reload(); }),
      ]),
      const SizedBox(height: 14),
      if (_reviewHistory) _auditView() else ...[
        _searchBox('Search pending listings'),
        const SizedBox(height: 14),
        if (matches.isEmpty) const AdminEmpty(title: 'No matching pending listings.', description: 'New listings awaiting moderation will appear here.', icon: Icons.fact_check_outlined),
        for (final item in _slice(matches)) Padding(padding: const EdgeInsets.only(bottom: 14), child: _reviewCard(item)),
        _pagination(matches.length),
      ],
      ]),
    ]);
  }

  Widget _reviewCard(Map<String, dynamic> item) {
    final photos = (item['imageUrls'] as List? ?? const []).whereType<String>().toList();
    final seller = item['seller'] as Map?;
    final info = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('${item['title']}', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
      const SizedBox(height: 6),
      Text([_categoryName(item['categoryId']), ..._subcategories.where((c) => c['id'] == item['subcategoryId']).map((c) => '${c['name']}')].join(' / ')),
      Text('₪${item['priceIls']} · Qty ${item['quantityAvailable']} · ${item['itemCondition']}'),
      const SizedBox(height: 8),
      Text('Seller: ${seller?['name'] ?? 'Unknown'} · Submitted ${_dateTime(item['updatedAt'] ?? item['createdAt'])}'),
      if (item['sellerId'] != null) TextButton.icon(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PublicProfileScreen(userId: '${item['sellerId']}'))),
        icon: const Icon(Icons.person_outline), label: const EngiText('View seller profile')),
      Text('${item['description'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis),
    ]);
    final cover = SizedBox(width: 150, height: 120, child: photos.isEmpty
      ? ColoredBox(color: Theme.of(context).colorScheme.surface, child: const Icon(Icons.image_not_supported_outlined))
      : InkWell(onTap: () => _reviewDetails(item), child: PrivateListingPhoto(path: photos.first)));
    return _panel(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LayoutBuilder(builder: (_, area) => area.maxWidth < 480
        ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [cover, const SizedBox(height: 12), info])
        : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [cover, const SizedBox(width: 18), Expanded(child: info)])),
      const Divider(height: 24),
      Wrap(spacing: 10, runSpacing: 8, children: [
        OutlinedButton.icon(onPressed: () => _reviewDetails(item), icon: const Icon(Icons.visibility_outlined), label: const EngiText('Full details')),
        OutlinedButton.icon(onPressed: () => _reviewListing(item, false), icon: const Icon(Icons.close), label: const EngiText('Reject')),
        FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: EngiColors.accentDark),
          onPressed: () => _reviewListing(item, true), icon: const Icon(Icons.check), label: const EngiText('Approve')),
      ]),
    ]));
  }

  Future<void> _reviewDetails(Map<String, dynamic> item) => showDialog<void>(context: context, builder: (context) => AlertDialog(
    title: Text('${item['title']}'),
    content: SizedBox(width: 680, child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('${item['description'] ?? ''}'),
      const SizedBox(height: 12),
      for (final path in (item['imageUrls'] as List? ?? const []).whereType<String>())
        SizedBox(height: 260, width: double.infinity, child: InteractiveViewer(child: PrivateListingPhoto(path: path))),
      const SizedBox(height: 12),
      const EngiText('Technical specifications', style: TextStyle(fontWeight: FontWeight.bold)),
      for (final spec in (item['specifications'] as List? ?? const []).whereType<String>()) Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(spec)),
      Text('Revision: ${item['revision']}'),
    ]))),
    actions: [TextButton(onPressed: () => Navigator.pop(context), child: const EngiText('Close'))],
  ));

  Widget _catalogView() {
    final matches = _components.where((p) => _matches([p['name'], p['id'], p['supplierName']]) &&
      (_category == null || p['categoryId'] == _category)).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AdminStats(items: [
        AdminStat('Catalog components', _components.length, Icons.memory),
        AdminStat('Categories covered', _components.map((p) => p['categoryId']).whereType<int>().toSet().length, Icons.category_outlined),
        AdminStat('Suppliers', _components.map((p) => p['supplierName']).whereType<String>().where((name) => name.trim().isNotEmpty).toSet().length, Icons.storefront_outlined),
        AdminStat('Matching components', matches.length, Icons.filter_alt_outlined),
      ]),
      const SizedBox(height: 16),
      AdminSection(title: 'All components', description: 'Manage the engineering component catalog.', count: matches.length, action: FilledButton.icon(onPressed: () => _editComponent(), icon: const Icon(Icons.add), label: const EngiText('Add component')), children: [
      _searchBox('Search components, IDs or suppliers'),
      const SizedBox(height: 12),
      Wrap(spacing: 20, crossAxisAlignment: WrapCrossAlignment.center, children: [
        _categoryFilter(),
      ]),
      const SizedBox(height: 12),
      if (matches.isNotEmpty) _table(['Component', 'Category', 'Supplier', 'Price', 'Actions'], [
        for (final item in _slice(matches)) DataRow(cells: [
          DataCell(Row(children: [
            SizedBox(width: 48, height: 44, child: ClipRRect(borderRadius: BorderRadius.circular(8), child: _catalogImage(item))),
            const SizedBox(width: 10),
            SizedBox(width: 200, child: Text('${item['name']}', maxLines: 2, overflow: TextOverflow.ellipsis)),
          ])),
          DataCell(EngiText(_categoryName(item['categoryId']))),
          DataCell(Text('${item['supplierName'] ?? '—'}')),
          DataCell(Text('₪${item['priceNis'] ?? '—'}')),
          DataCell(Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(tooltip: 'Edit component', onPressed: () => _editComponent(item), icon: const Icon(Icons.edit_outlined)),
            IconButton(tooltip: 'Delete component', onPressed: () => _deleteComponent(item), icon: const Icon(Icons.delete_outline)),
          ])),
        ]),
      ]),
      _pagination(matches.length),
      if (matches.isEmpty) const AdminEmpty(title: 'No matching components.', description: 'Try another search or filter.', icon: Icons.memory),
      ]),
    ]);
  }

  Widget _catalogImage(Map<String, dynamic> item) {
    final url = _imageApi.resolveCatalogImage(item['imageUrl']);
    return url == null ? const Icon(Icons.memory) : Image.network(url, fit: BoxFit.contain,
      webHtmlElementStrategy: EngiProductCard.imageStrategy(url),
      errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined));
  }

  Widget _groupsView(bool sub) {
    final rows = (sub ? _subcategories : _categories).where((item) =>
      _matches([item['name'], if (sub) _categoryName(item['categoryId'])]) &&
      (!sub || _category == null || item['categoryId'] == _category)).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AdminStats(items: [
        AdminStat(sub ? 'Subcategories' : 'Categories', (sub ? _subcategories : _categories).length, Icons.category_outlined),
        AdminStat(sub ? 'Parent categories' : 'Subcategories', sub ? _categories.length : _subcategories.length, Icons.account_tree_outlined),
        AdminStat('Catalog components', _components.length, Icons.memory),
        AdminStat('Student listings', (sub ? _subcategoryCounts : _categoryCounts).values.fold<int>(0, (sum, count) => sum + count), Icons.storefront_outlined),
      ]),
      const SizedBox(height: 16),
      AdminSection(title: sub ? 'All subcategories' : 'All categories', description: sub ? 'Organize components within parent categories.' : 'Organize the marketplace catalog.', count: rows.length, action: FilledButton.icon(onPressed: sub && _categories.isEmpty ? null : () => _createCategory(sub: sub), icon: const Icon(Icons.add), label: EngiText(sub ? 'Add subcategory' : 'Add category')), children: [
      _searchBox(sub ? 'Search subcategories' : 'Search categories'),
      const SizedBox(height: 12),
      if (sub) Align(alignment: AlignmentDirectional.centerStart, child: _categoryFilter()),
      const SizedBox(height: 12),
      if (rows.isEmpty) const AdminEmpty(title: 'No matching results.', description: 'Try another search or filter.', icon: Icons.category_outlined)
      else _table(['Name', if (sub) 'Parent category', 'Catalog components', 'Student listings', if (!sub) 'Subcategories', 'Actions'], [
        for (final item in _slice(rows)) DataRow(cells: [
          DataCell(EngiText('${item['name']}')),
          if (sub) DataCell(EngiText(_categoryName(item['categoryId']))),
          DataCell(Text('${_components.where((p) => p[sub ? 'subcategoryId' : 'categoryId'] == item['id']).length}')),
          DataCell(Text('${(sub ? _subcategoryCounts : _categoryCounts)[item['id']] ?? 0}')),
          if (!sub) DataCell(Text('${_subcategories.where((p) => p['categoryId'] == item['id']).length}')),
          DataCell(Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(tooltip: 'Rename', onPressed: () => _renameGroup(item, sub: sub), icon: const Icon(Icons.edit_outlined)),
            IconButton(tooltip: 'Delete', onPressed: () => _deleteGroup(item, sub: sub), icon: const Icon(Icons.delete_outline)),
          ])),
        ]),
      ]),
      _pagination(rows.length),
      ]),
    ]);
  }

  void _applyAudit() {
    setState(() => _auditPage = 0);
    _reload();
  }

  String _shortAuditId(String id) {
    if (id.length <= 18) return id;
    return '${id.substring(0, 8)}…${id.substring(id.length - 4)}';
  }

  Color _auditActionColor(Object? action) {
    final key = action.toString();
    if (key == 'listing.rejected' || key.endsWith('.deleted') || key == 'user.self_deleted') {
      return Theme.of(context).colorScheme.error;
    }
    return key == 'listing.approved' || key == 'project.approved' ? Theme.of(context).colorScheme.secondary : Theme.of(context).colorScheme.onSurfaceVariant;
  }

  Map<String, String> get _auditActors {
    final actors = <String, String>{
      for (final user in _users) '${user['id']}': '${user['name']}',
    };
    for (final row in _audit) {
      final id = '${row['actorId']}';
      if (row['actorId'] == null || id.isEmpty) continue;
      actors.putIfAbsent(id, () => 'Former account · ${_shortAuditId(id)}');
    }
    // Keep the selected option valid even when a filtered page is empty.
    if (_auditActor.isNotEmpty) {
      actors.putIfAbsent(_auditActor, () => 'Actor · ${_shortAuditId(_auditActor)}');
    }
    return actors;
  }

  Future<void> _copyAuditId(String id) async {
    try {
      await Clipboard.setData(ClipboardData(text: id));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: EngiText('Target ID copied')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: EngiText('Could not copy ID. Open the target to select it manually.')),
      );
    }
  }

  Widget _auditTarget(Map<String, dynamic> row) {
    final id = '${row['targetId']}';
    final name = row['targetName']?.toString();
    final hasName = name != null && name.trim().isNotEmpty;
    return SizedBox(width: 180, child: Row(children: [
      Expanded(child: Tooltip(
        message: id,
        child: Text(hasName ? name : _shortAuditId(id),
          maxLines: 2, overflow: TextOverflow.ellipsis),
      )),
      IconButton(
        tooltip: 'Copy target ID',
        icon: const Icon(Icons.copy_outlined, size: 16),
        onPressed: () => _copyAuditId(id),
        visualDensity: VisualDensity.compact,
      ),
    ]));
  }

  Widget _auditView() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    if (!_reviewHistory) ...[
      AdminStats(items: [
        AdminStat('Events on this page', _audit.length, Icons.history),
        AdminStat('Actors on this page', _audit.map((row) => row['actorId'] ?? row['actorName']).whereType<String>().toSet().length, Icons.people_outline),
        AdminStat('Action types on this page', _audit.map((row) => row['action']).whereType<String>().toSet().length, Icons.fact_check_outlined),
        AdminStat('Current page', _auditPage + 1, Icons.description_outlined),
      ]),
      const SizedBox(height: 16),
    ],
    AdminSection(title: _reviewHistory ? 'Decision history' : 'Administrative activity', description: 'Review recorded administrative actions.', children: [
    TextField(controller: _auditSearch, maxLength: 200,
      onSubmitted: (_) => _applyAudit(),
      decoration: InputDecoration(hintText: context.tr('Search actions, targets, or reasons'),
        prefixIcon: const Icon(Icons.search), counterText: '',
        suffixIcon: IconButton(tooltip: 'Search audit log', onPressed: _applyAudit, icon: const Icon(Icons.arrow_forward)))),
    const SizedBox(height: 12),
    Wrap(spacing: 16, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
      DropdownButton<String>(value: _auditAction, items: [
        const DropdownMenuItem(value: '', child: EngiText('All actions')),
        for (final entry in _actionNames.entries)
          if (!_reviewHistory || entry.key.startsWith('listing.'))
            DropdownMenuItem(value: entry.key, child: EngiText(entry.value)),
      ], onChanged: (value) { if (value != null) { setState(() => _auditAction = value); _applyAudit(); } }),
      DropdownButton<String>(value: _auditActor, items: [
        const DropdownMenuItem(value: '', child: EngiText('All actors')),
        for (final actor in _auditActors.entries)
          DropdownMenuItem(value: actor.key, child: Text(actor.value)),
      ], onChanged: (value) { if (value != null) { setState(() => _auditActor = value); _applyAudit(); } }),
      OutlinedButton.icon(icon: const Icon(Icons.date_range), label: EngiText(_auditRange == null ? 'All dates'
        : '${_date(_auditRange!.start)} – ${_date(_auditRange!.end)}'), onPressed: () async {
          final now = DateTime.now();
          final range = await showDateRangePicker(context: context, firstDate: DateTime(2020),
            lastDate: DateTime(now.year + 1), initialDateRange: _auditRange);
          if (mounted && range != null) { setState(() => _auditRange = range); _applyAudit(); }
        }),
      TextButton(onPressed: () { setState(_resetAudit); _reload(); }, child: const EngiText('Reset filters')),
    ]),
    const SizedBox(height: 16),
    if (_audit.isEmpty) const AdminEmpty(title: 'No matching audit events.', description: 'Try another search or filter.', icon: Icons.history)
    else _table(['Date and time', 'Action', 'Actor', 'Target', 'Detail'], [
      for (final row in _audit) DataRow(cells: [
        DataCell(Text(_dateTime(row['createdAt']), textDirection: TextDirection.ltr)),
        DataCell(_statusTag(_actionName(row['action']), _auditActionColor(row['action']))),
        DataCell(Text('${row['actorName']} · ${context.tr('${row['actorRole']}')}')),
        DataCell(_auditTarget(row),
          onTap: () => showDialog<void>(context: context, builder: (context) => AlertDialog(
            title: Text('${row['targetName'] ?? 'Target identifier'}'), content: SelectableText('${row['targetId']}'),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const EngiText('Close'))]))),
        DataCell(SizedBox(width: 180, child: Text('${row['detail']}', maxLines: 2, overflow: TextOverflow.ellipsis)),
          onTap: () => showDialog<void>(context: context, builder: (context) => AlertDialog(
            title: EngiText(_actionName(row['action'])), content: SelectableText('${row['createdAt']}\n${row['targetId']}\n${row['detail']}'),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const EngiText('Close'))]))),
      ]),
    ]),
    Row(mainAxisAlignment: MainAxisAlignment.end, children: [
      Expanded(child: Text('${_audit.length} ${context.tr('Events on this page').toLowerCase()}', style: Theme.of(context).textTheme.bodySmall)),
      IconButton(tooltip: 'Previous audit page', onPressed: _auditPage > 0 ? () { setState(() => _auditPage--); _reload(); } : null, icon: const Icon(Icons.chevron_left)),
      Text(context.isArabic ? 'الصفحة ${_auditPage + 1}' : 'Page ${_auditPage + 1}'),
      IconButton(tooltip: 'Next audit page', onPressed: _hasMore ? () { setState(() => _auditPage++); _reload(); } : null, icon: const Icon(Icons.chevron_right)),
    ]),
    ]),
  ]);

  int? _count(String key) => _dashboardFailed ? null : (_dashboard?[key] as num?)?.toInt();
  int get _attention => _pendingListings.length + (_count('pendingProjects') ?? 0) + (_count('reports') ?? 0);

  void _openUsers(String status) {
    _navigate(1);
    if (_tab == 1) setState(() => _status = status);
  }

  Future<void> _searchAdministration() async {
    final selected = await showDialog<(int,String)>(context: context, builder: (ctx) {
      var query = '';
      return StatefulBuilder(builder: (ctx, update) => AlertDialog(
        title: const EngiText('Search administration'),
        content: SizedBox(width: 480, height: 360, child: Column(children: [
          TextField(autofocus:true, onChanged:(value)=>update(()=>query=value.trim().toLowerCase()),
            decoration: InputDecoration(prefixIcon:const Icon(Icons.search),hintText:ctx.tr('Search users, components or sections'))),
          const SizedBox(height:12),
          Expanded(child: ListView(children:[
            for(var i=0;i<_titles.length;i++)
              if (_titles[i].toLowerCase().contains(query) || ctx.tr(_titles[i]).toLowerCase().contains(query))
                ListTile(leading:Icon(_icons[i]),title:EngiText(_titles[i]),trailing:const Icon(Icons.chevron_right),
                  onTap:()=>Navigator.pop(ctx,(i,''))),
            if(query.isNotEmpty)...[
              for(final user in _users.where((u)=>'${u['name']} ${u['username']} ${u['email']}'.toLowerCase().contains(query)).take(5))
                ListTile(leading:const Icon(Icons.person_outline),title:Text('${user['name']}'),
                  subtitle:Text('${user['email']}'),onTap:()=>Navigator.pop(ctx,(1,'${user['email']}'))),
              for(final component in _components.where((c)=>'${c['name']}'.toLowerCase().contains(query)).take(5))
                ListTile(leading:const Icon(Icons.memory),title:Text('${component['name']}'),
                  onTap:()=>Navigator.pop(ctx,(2,'${component['name']}'))),
            ],
          ])),
        ])),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const EngiText('Close'))],
      ));
    });
    if (mounted && selected != null) {
      _navigate(selected.$1);
      if (_tab == selected.$1 && selected.$2.isNotEmpty) {
        setState(() { _search = selected.$2; _searchController.text = _search; _page = 0; });
      }
    }
  }

  Widget _overview({bool analytics = false}) {
    final stats = <AdminMetric>[
      AdminMetric('Total users',_users.length,Icons.people_outline,()=>_openUsers('All statuses'),seriesKey:'users'),
      AdminMetric('Catalog components',_components.length,Icons.memory,()=>_navigate(2),seriesKey:'components'),
      AdminMetric('Categories',_categories.length,Icons.category_outlined,()=>_navigate(3)),
      AdminMetric('Pending listing reviews',_pendingListings.length,Icons.fact_check_outlined,()=>_navigate(5),attention:true),
      AdminMetric('Active accounts',_users.where((u)=>u['status']=='ACTIVE').length,Icons.people_outline,()=>_openUsers('ACTIVE')),
      AdminMetric('Suspended accounts',_users.where((u)=>u['status']=='SUSPENDED').length,Icons.person_off_outlined,()=>_openUsers('SUSPENDED'),attention:true),
    ];
    final tasks = <AdminTask>[
      AdminTask('Pending listing reviews',_pendingListings.length,Icons.fact_check_outlined,()=>_navigate(5)),
      AdminTask('Hardware projects to review',_count('pendingProjects'),Icons.precision_manufacturing_outlined,()=>_navigate(8)),
      AdminTask('Reported content',_count('reports'),Icons.flag_outlined,()=>_navigate(7)),
    ];
    final actions = <AdminAction>[
      AdminAction('Review listings','Review pending listings',Icons.fact_check_outlined,()=>_navigate(5)),
      AdminAction('Review projects','Review hardware projects',Icons.precision_manufacturing_outlined,()=>_navigate(8)),
      AdminAction('Manage users','Manage user accounts',Icons.people_outline,()=>_navigate(1)),
      AdminAction('Manage categories','Organize categories',Icons.category_outlined,()=>_navigate(3)),
      AdminAction('Add component','Add a catalog component',Icons.add_box_outlined,()=>_editComponent()),
      AdminAction('Reports Center','Review content reports',Icons.flag_outlined,()=>_navigate(7)),
    ];
    final activity = <AdminActivity>[
      for(final row in _audit.take(8))
        AdminActivity(_actionName(row['action']),[row['actorName'],row['targetName']].whereType<String>().join(' · '),
          DateTime.tryParse('${row['createdAt']}'),_activityIcon(row['action'])),
      if (!_dashboardFailed)
        for(final row in (_dashboard?['recent'] as List? ?? const []))
          AdminActivity('New user registered','${row['name']}',DateTime.tryParse('${row['createdAt']}'),Icons.person_add_outlined),
    ]..sort((a,b)=>(b.date??DateTime.fromMillisecondsSinceEpoch(0)).compareTo(a.date??DateTime.fromMillisecondsSinceEpoch(0)));
    return AdminDashboardOverview(metrics:stats,tasks:tasks,actions:actions,activity:activity,
      history:_dashboardFailed ? const [] : (_dashboard?['history'] as List? ?? const []),
      days:_days,onDaysChanged:(days)=>setState(()=>_days=days),onAudit:()=>_navigate(6),
      analytics:analytics, unavailable:_dashboardFailed, extraMetrics:{
        'Published projects':_count('projects'),'Available listings':_count('listings'),
        'Community posts':_count('posts'),'Total orders':_count('orders'),
        'Active orders':_count('activeOrders'),'Completed orders':_count('completedOrders'),
        'Categories':_categories.length,'Active accounts':_users.where((u)=>u['status']=='ACTIVE').length,
        'Suspended accounts':_users.where((u)=>u['status']=='SUSPENDED').length,
      });
  }

  Widget _adminNavItem(String label,IconData icon,VoidCallback onTap,{bool selected=false,int? count}) {
    final foreground=selected?const Color(0xFFF9F2E5):EngiColors.canvas;
    return Padding(padding:const EdgeInsets.only(bottom:2),child:Tooltip(message:context.tr(label),child:Semantics(
      button:true,selected:selected,child:Material(color:Colors.transparent,
        borderRadius:BorderRadius.circular(10),child:Ink(decoration:BoxDecoration(borderRadius:BorderRadius.circular(10),
          gradient:selected?const LinearGradient(colors:[Color(0xFF27AAA2),Color(0xFF087D78)]):null),child:InkWell(onTap:onTap,borderRadius:BorderRadius.circular(10),
          hoverColor:EngiColors.canvas.withValues(alpha:.10),child:ConstrainedBox(
            constraints:const BoxConstraints(minHeight:32),child:Padding(
              padding:EdgeInsets.symmetric(horizontal:_collapsed?0:12,vertical:5),
              child:Row(mainAxisAlignment:_collapsed?MainAxisAlignment.center:MainAxisAlignment.start,children:[
                Icon(icon,color:foreground,size:19),
                if(!_collapsed)...[const SizedBox(width:10),Expanded(child:EngiText(label,maxLines:1,overflow:TextOverflow.ellipsis,
                  style:TextStyle(color:foreground,fontSize:14,fontWeight:selected?FontWeight.w700:FontWeight.w500))),
                  if((count??0)>0)Container(padding:const EdgeInsets.symmetric(horizontal:6,vertical:2),
                    decoration:BoxDecoration(color:foreground.withValues(alpha:.16),borderRadius:BorderRadius.circular(10)),
                    child:Text(count!>99?'99+':'$count',style:TextStyle(color:foreground,fontSize:11,fontWeight:FontWeight.bold))),
                ],
              ])))))))));
  }

  Widget _navigation() {
    final rule = EngiColors.canvas.withValues(alpha:.22);
    final groups = [('Main',[0,1]),('Content management',[2,3,4,5]),
      ('Administration',[6,7,8,10]),('Analytics & reports',[9])];
    return AnimatedContainer(duration:MediaQuery.disableAnimationsOf(context)?Duration.zero:const Duration(milliseconds:180),
      width:_collapsed?76:234,
      child: Material(color:Theme.of(context).brightness==Brightness.dark?EngiColors.darkSurface:EngiColors.primary,
        child: Container(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,
          colors:Theme.of(context).brightness==Brightness.dark?[EngiColors.darkSurface,EngiColors.darkCanvas]:
            [const Color(0xFF542313),const Color(0xFF6A2D16),const Color(0xFF542313)])),
          padding:EdgeInsets.fromLTRB(_collapsed?8:19,18,_collapsed?8:14,8),
          child: LayoutBuilder(builder:(context,area)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            Align(
              alignment: _collapsed ? Alignment.center : AlignmentDirectional.centerStart,
              child: EngiBrand(onBrown:true,compact:_collapsed,markOnly:_collapsed,showMonogram:false),
            ),
            const SizedBox(height:10),Divider(color:rule,height:1),const SizedBox(height:5),
            Expanded(child:ScrollConfiguration(behavior:ScrollConfiguration.of(context).copyWith(scrollbars:false),
              child:ListView(controller:_navigationScroll,primary:false,padding:EdgeInsets.zero,children:[
                for(final (index,group) in groups.indexed)...[
                  if(index>0 && !_collapsed) Divider(color:rule,height:9),
                  if(!_collapsed) Padding(padding:const EdgeInsets.fromLTRB(10,5,10,3),child:Text(context.tr(group.$1).toUpperCase(),
                    style:TextStyle(color:EngiColors.canvas.withValues(alpha:.88),fontSize:10,fontWeight:FontWeight.w700,letterSpacing:1.2))),
                  for(final i in group.$2) _adminNavItem(_titles[i],_icons[i],()=>_navigate(i),
                    selected:_tab==i,count:i==5?_pendingListings.length:i==8?_count('pendingProjects'):i==7?_count('reports'):null),
                  const SizedBox(height:4),
                ],
                if(!_collapsed && area.maxHeight<820)
                  SizedBox(height:(area.maxHeight-635).clamp(0.0,58.0).toDouble(),
                    child:AdminBridgeWatermark(color:const Color(0xFFD38A4D).withValues(alpha:.32))),
              ]))),
            if(!_collapsed && area.maxHeight>=820)
              SizedBox(height:70,child:AdminBridgeWatermark(color:const Color(0xFFD38A4D).withValues(alpha:.32))),
            _adminNavItem(_collapsed?'Expand sidebar':'Collapse sidebar',_collapsed?Icons.keyboard_double_arrow_right:Icons.keyboard_double_arrow_left,
              ()=>setState(()=>_collapsed=!_collapsed)),
            Divider(color:rule,height:1),
            _adminNavItem('Back to EngiBridge',Icons.arrow_back,()=>Navigator.maybePop(context)),
          ]))),
      ));
  }

  Widget _header(bool wide) {
    final theme=Theme.of(context);
    final user=authSession.user;
    final identity=_users.where((row)=>row['id']==user?.id).firstOrNull;
    final title=Column(key:const ValueKey('admin-header-title'),mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
      EngiText(_tab==0?'Admin Dashboard':_titles[_tab],style:theme.textTheme.headlineMedium?.copyWith(
        fontFamily:'EngiSerif',fontSize:32,color:theme.colorScheme.primary,fontWeight:FontWeight.bold)),
      const SizedBox(height:3),
      EngiText(_tab==0?'Manage your engineering platform, users, content, and reviews in one place.':'Manage your engineering platform.',style:theme.textTheme.bodySmall,maxLines:2),
    ]);
    Widget controls(bool expandedSearch) => Row(mainAxisSize:MainAxisSize.min,children:[
      if(wide) OutlinedButton(onPressed:_searchAdministration,style:OutlinedButton.styleFrom(
        padding:const EdgeInsets.symmetric(horizontal:12,vertical:10),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(11))),
        child:Row(mainAxisSize:MainAxisSize.min,children:[
          const Icon(Icons.search,size:19),const SizedBox(width:8),
          if(expandedSearch) const SizedBox(width:174,child:EngiText('Search administration',maxLines:1,overflow:TextOverflow.ellipsis))
          else const EngiText('Search administration'),
          if(expandedSearch) ...[const SizedBox(width:8),Container(
            padding:const EdgeInsets.symmetric(horizontal:5,vertical:2),
            decoration:BoxDecoration(border:Border.all(color:theme.colorScheme.outlineVariant),borderRadius:BorderRadius.circular(5)),
            child:Text('Ctrl + K',style:theme.textTheme.labelSmall))],
        ])) else IconButton(onPressed:_searchAdministration,tooltip:context.tr('Search administration'),icon:const Icon(Icons.search)),
      IconButton(tooltip:'Refresh administration',onPressed:_loading||_busy?null:_tab==7
        ?()=>setState(()=>_reportRevision++):_tab==8?(){setState(()=>_projectReviewRevision++);_loadDashboard();}:_tab==10?(){setState(()=>_ordersRevision++);_loadDashboard();}:_reload,icon:const Icon(Icons.refresh)),
      PopupMenuButton<int>(tooltip:context.tr('Requires attention'),onSelected:_navigate,
        icon:Badge(isLabelVisible:_attention>0,label:Text('$_attention'),child:const Icon(Icons.notifications_none)),
        itemBuilder:(_)=>[
          PopupMenuItem(value:5,child:EngiText('Pending listing reviews')),
          PopupMenuItem(value:8,child:EngiText('Hardware projects to review')),
          PopupMenuItem(value:7,child:EngiText('Reported content')),
        ]),
      if(user!=null) ...[
        const SizedBox(width:6),
        SizedBox(height:34,child:VerticalDivider(width:12,color:theme.colorScheme.outlineVariant)),
        PopupMenuButton<int>(tooltip:context.tr('Administration'),onSelected:(value){
          if(value==0) {
            Navigator.maybePop(context);
          } else {
            _navigate(1);
          }
        },
          itemBuilder:(_)=>const [PopupMenuItem(value:1,child:EngiText('Manage users')),PopupMenuItem(value:0,child:EngiText('Back to EngiBridge'))],
          child:Row(mainAxisSize:MainAxisSize.min,children:[
            ProfileAvatar(name:user.name,url:ProfileIdentity.mediaUrl(identity?['avatarUrl']),radius:21),
            if(wide)...[const SizedBox(width:8),EngiText(user.role),const Icon(Icons.expand_more,size:18)],
          ])),
      ],
    ]);
    return LayoutBuilder(builder:(context,area)=>Container(
      padding:const EdgeInsets.only(bottom:8),
      child:area.maxWidth>=850?Row(children:[
        Container(width:4,height:52,decoration:BoxDecoration(color:theme.colorScheme.primary,borderRadius:BorderRadius.circular(4))),
        const SizedBox(width:14),Expanded(child:Stack(alignment:AlignmentDirectional.centerStart,children:[
          PositionedDirectional(end:0,top:0,bottom:0,child:SizedBox(width:220,child:AdminBridgeWatermark(color:theme.colorScheme.primary.withValues(alpha:.10)))),
          Align(alignment:AlignmentDirectional.centerStart,child:title),
        ])),const SizedBox(width:12),controls(area.maxWidth>=1160),
      ]):Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Row(children:[if(!wide)IconButton(onPressed:()=>Navigator.maybePop(context),icon:const Icon(Icons.arrow_back)),Expanded(child:title)]),
        const SizedBox(height:10),Align(alignment:AlignmentDirectional.centerEnd,child:controls(false)),
      ])));
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: <ShortcutActivator, VoidCallback>{
      const SingleActivator(LogicalKeyboardKey.keyK, control:true): () { _searchAdministration(); },
    },
    child:Focus(autofocus:true,child:Scaffold(
    backgroundColor:Theme.of(context).brightness==Brightness.dark?EngiColors.darkCanvas:const Color(0xFFF5E8D7),
    body:SafeArea(child:LayoutBuilder(builder:(context,area){
      final wide=area.maxWidth>=EngiBreakpoints.desktop;
      final content=Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        if(_loading||_busy)const LinearProgressIndicator(),
        if(_error!=null)_panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(_error!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
          TextButton(onPressed:_reload,child:const EngiText('Retry')),
        ]))else if(!_loading)AbsorbPointer(absorbing:_busy,child:switch(_tab){
          0=>_overview(),1=>_usersView(),2=>_catalogView(),3=>_groupsView(false),
          4=>_groupsView(true),5=>_reviewView(),7=>AdminReportsCenter(key:ValueKey(_reportRevision)),
          8=>AdminProjectReviews(refreshVersion:_projectReviewRevision, pendingCount:_count('pendingProjects'), publishedCount:_count('projects'), onChanged:_loadDashboard),9=>_overview(analytics:true),10=>AdminOrdersView(key:ValueKey(_ordersRevision), totalOrders:_count('orders'), activeOrders:_count('activeOrders'), completedOrders:_count('completedOrders'), onChanged:_loadDashboard),_=>_auditView(),
        }),
      ]);
      return Row(children:[
        if(wide)_navigation(),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Material(
            key:const ValueKey('admin-fixed-header'),
            color:Theme.of(context).brightness==Brightness.dark?EngiColors.darkCanvas:const Color(0xFFF5E8D7),
            child:Padding(padding:EdgeInsets.fromLTRB(wide?24:16,wide?16:10,wide?24:16,0),
              child:Align(alignment:Alignment.topCenter,child:ConstrainedBox(
                constraints:const BoxConstraints(maxWidth:1440),
                child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
                  if(!wide) DropdownButton<int>(value:_tab,isExpanded:true,items:[
                    for(var i=0;i<_titles.length;i++)DropdownMenuItem(value:i,child:EngiText(_titles[i]))],
                    onChanged:_loading||_busy?null:(v){if(v!=null){_navigate(v);}}),
                  _header(wide),
                ]),
              ))),
          ),
          Divider(height:1,color:Theme.of(context).colorScheme.outlineVariant.withValues(alpha:.45)),
          Expanded(child:EngiPageScroll(key:ValueKey(_tab),maxWidth:1440,showBackToTop:true,
            padding:EdgeInsets.fromLTRB(wide?24:16,12,wide?24:16,wide?24:16),child:content)),
        ])),
      ]);
    })),
  )));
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
  late final TextEditingController specifications;
  late final TextEditingController datasheetUrl;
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
    specifications = TextEditingController(text: (v['specifications'] as List?)?.join('\n') ?? '');
    datasheetUrl = TextEditingController(text: '${v['datasheetUrl'] ?? ''}');
    categoryId = v['categoryId'] as int?;
    subcategoryId = v['subcategoryId'] as int?;
    featured = v['featured'] == true;
  }

  @override
  void dispose() {
    for (final controller in [id, name, description, price, imageUrl, supplierName, supplierProductUrl, specifications, datasheetUrl]) {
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
      'specifications': specifications.text.split('\n').map((s) => s.trim()).where((s) => s.isNotEmpty).toList(),
      'datasheetUrl': datasheetUrl.text.trim().isEmpty ? null : datasheetUrl.text.trim(),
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
    if (RegExp(r'^/media/catalog/[a-f0-9]{64}\.(webp|png|jpg|jpeg|gif)$').hasMatch(text.trim())) return null;
    return _validHttps(text);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: EngiText(widget.initial == null ? 'Add component' : 'Edit component'),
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
            TextFormField(controller: specifications, minLines: 2, maxLines: 5,
              decoration: const InputDecoration(labelText: 'Technical specifications',
                helperText: 'One verified Name: Value per line'),
              validator: (text) {
                final rows = (text ?? '').split('\n').map((s) => s.trim()).where((s) => s.isNotEmpty);
                if (rows.length > 30 || rows.any((s) => s.length > 250 ||
                    s.indexOf(':') <= 0 || s.substring(s.indexOf(':') + 1).trim().isEmpty)) {
                  return 'Use up to 30 valid Name: Value lines';
                }
                return null;
              }),
            TextFormField(controller: datasheetUrl,
              decoration: const InputDecoration(labelText: 'Datasheet HTTPS URL (optional)'),
              validator: _validHttps),
            DropdownButtonFormField<int>(
              initialValue: categoryId,
              decoration: const InputDecoration(labelText: 'Category'),
              items: [
                const DropdownMenuItem<int>(value: null, child: EngiText('Uncategorized')),
                ...widget.categories.map((c) => DropdownMenuItem<int>(
                  value: c['id'] as int, child: EngiText('${c['name']}'))),
              ],
              onChanged: (v) => setState(() { categoryId = v; subcategoryId = null; }),
            ),
            DropdownButtonFormField<int>(
              key: ValueKey(categoryId),
              initialValue: subcategoryId,
              decoration: const InputDecoration(labelText: 'Subcategory'),
              items: [
                const DropdownMenuItem<int>(value: null, child: EngiText('None')),
                ...widget.subcategories.where((s) => s['categoryId'] == categoryId).map((s) =>
                  DropdownMenuItem<int>(value: s['id'] as int, child: EngiText('${s['name']}'))),
              ],
              onChanged: (v) => setState(() => subcategoryId = v),
            ),
            SwitchListTile(
              title: const EngiText('Featured'),
              value: featured,
              onChanged: (v) => setState(() => featured = v),
            ),
          ]),
        ),
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const EngiText('Cancel')),
      FilledButton(onPressed: _save, child: const EngiText('Save')),
    ],
  );
}
