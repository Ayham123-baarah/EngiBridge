// ARCHIVED: former Supabase implementation, retained for migration reference.
// Not part of the active Flutter application.
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Owner / delegated moderator console. All writes are checked by secure RPCs.
/// UI visibility is only convenience: it is NOT the authorization boundary.
class AdministrationScreen extends StatefulWidget {
  const AdministrationScreen({super.key});

  @override
  State<AdministrationScreen> createState() => _AdministrationScreenState();
}

class _AdministrationScreenState extends State<AdministrationScreen> {
  final _db = Supabase.instance.client;
  late Future<_AdminData> _data;
  String? _workingId;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() => _data = _load();

  Future<_AdminData> _load() async {
    final userId = _db.auth.currentUser?.id;
    if (userId == null) throw StateError('Sign in first');
    final myRoles = await _db.from('user_roles')
        .select('role').eq('user_id', userId).limit(1);
    final isOwner = myRoles.isNotEmpty && myRoles.first['role'] == 'owner';
    final canReview = await _db.rpc('engi_has_permission',
        params: {'p_permission': 'marketplace.review'}) == true;
    final canApprove = await _db.rpc('engi_has_permission',
        params: {'p_permission': 'marketplace.approve'}) == true;
    final canReject = await _db.rpc('engi_has_permission',
        params: {'p_permission': 'marketplace.reject'}) == true;
    final canReviewProjects = await _db.rpc('engi_has_permission',
        params: {'p_permission': 'projects.review'}) == true;
    final canApproveProjects = await _db.rpc('engi_has_permission',
        params: {'p_permission': 'projects.approve'}) == true;
    final canRejectProjects = await _db.rpc('engi_has_permission',
        params: {'p_permission': 'projects.reject'}) == true;
    if (!isOwner && !canReview && !canApprove && !canReject &&
        !canReviewProjects && !canApproveProjects && !canRejectProjects) {
      throw StateError('No administration permissions assigned');
    }

    final List<Map<String, dynamic>> pending =
        (canReview || canApprove || canReject)
        ? List<Map<String, dynamic>>.from(await _db
            .from('marketplace_listings')
            .select('id,title,description,price_ils,item_condition,quantity_available')
            .eq('status', 'pending').order('created_at', ascending: true))
        : <Map<String, dynamic>>[];
    final List<Map<String, dynamic>> pendingProjects =
        (canReviewProjects || canApproveProjects || canRejectProjects)
        ? List<Map<String, dynamic>>.from(await _db
            .from('project_submissions')
            .select('id,title,description,technologies,repository_url')
            .eq('status', 'pending').order('created_at', ascending: true))
        : <Map<String, dynamic>>[];
    final List<Map<String, dynamic>> users = isOwner
        ? List<Map<String, dynamic>>.from(await _db.from('profiles')
            .select('id,display_name').order('display_name'))
        : <Map<String, dynamic>>[];
    final List<Map<String, dynamic>> roles = isOwner
        ? List<Map<String, dynamic>>.from(await _db.from('user_roles')
            .select('user_id,role'))
        : <Map<String, dynamic>>[];
    final List<Map<String, dynamic>> grants = isOwner
        ? List<Map<String, dynamic>>.from(await _db.from('admin_permissions')
            .select('user_id,permission_code'))
        : <Map<String, dynamic>>[];
    final List<Map<String, dynamic>> permissions = isOwner
        ? List<Map<String, dynamic>>.from(await _db.from('permissions')
            .select('permission_code,description').order('permission_code'))
        : <Map<String, dynamic>>[];

    return _AdminData(
      isOwner: isOwner, canApprove: canApprove, canReject: canReject,
      canReview: canReview, pending: pending, pendingProjects: pendingProjects,
      canReviewProjects: canReviewProjects,
      canApproveProjects: canApproveProjects,
      canRejectProjects: canRejectProjects,
      users: users,
      roles: roles, grants: grants, permissions: permissions,
    );
  }

  Future<void> _run(String key, Future<void> Function() task) async {
    if (_workingId != null) return;
    setState(() => _workingId = key);
    try {
      await task();
      if (!mounted) return;
      setState(_reload);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saved successfully.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Action failed: $error')));
    } finally {
      if (mounted) setState(() => _workingId = null);
    }
  }

  Future<void> _moderate(
      Map<String, dynamic> item, String decision) async {
    final id = item['id'] as String;
    String note = '';
    if (decision == 'rejected') {
      final controller = TextEditingController();
      try {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Reject listing'),
            content: TextField(
              controller: controller, maxLength: 1000, maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Reason (at least 5 characters)'),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Reject')),
            ],
          ),
        );
        if (confirmed != true) return;
        note = controller.text.trim();
        if (note.length < 5) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Please enter a longer reason.')));
          }
          return;
        }
      } finally {
        controller.dispose();
      }
    } else {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Approve listing?'),
          content: Text('${item['title']} will become publicly visible.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Approve')),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    await _run(id, () async {
      await _db.rpc('engi_moderate_marketplace_listing', params: {
        'p_listing_id': id, 'p_decision': decision,
        'p_review_note': note.isEmpty ? null : note,
      });
    });
  }

  Future<void> _moderateProject(Map<String, dynamic> project, String decision) async {
    final id = project['id'] as String;
    String? note;
    if (decision == 'rejected') {
      final controller = TextEditingController();
      try {
        final confirmed = await showDialog<bool>(context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Reject project'),
            content: TextField(controller: controller, maxLength: 1000,
              maxLines: 3, decoration: const InputDecoration(
                labelText: 'Reason (at least 5 characters)')),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Reject')),
            ],
          ));
        if (confirmed != true) return;
        note = controller.text.trim();
        if (note.length < 5) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Enter at least 5 characters.')));
          }
          return;
        }
      } finally {
        controller.dispose();
      }
    } else {
      final confirmed = await showDialog<bool>(context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Approve project?'),
          content: Text('${project['title']} will become publicly visible.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Approve')),
          ],
        ));
      if (confirmed != true) return;
    }
    await _run('project:$id', () async {
      await _db.rpc('engi_moderate_project', params: {
        'p_project_id': id, 'p_decision': decision,
        'p_review_note': note,
      });
    });
  }

  Widget _projectQueue(_AdminData data) {
    if (!data.canReviewProjects && !data.canApproveProjects &&
        !data.canRejectProjects) {
      return const Card(child: Padding(
        padding: EdgeInsets.all(16),
        child: Text('Projects review permission is required to view the queue.')));
    }
    if (data.pendingProjects.isEmpty) {
      return const Card(child: Padding(
        padding: EdgeInsets.all(16), child: Text('No pending projects.')));
    }
    return Column(children: [
      for (final project in data.pendingProjects)
        Card(child: Padding(padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${project['title']}',
              style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            Text('${project['description']}'),
            const SizedBox(height: 8),
            Wrap(spacing: 10, children: [
              if (data.canApproveProjects)
                FilledButton.icon(
                  onPressed: _workingId == null
                    ? () => _moderateProject(project,'approved') : null,
                  icon: const Icon(Icons.check), label: const Text('Approve')),
              if (data.canRejectProjects)
                OutlinedButton.icon(
                  onPressed: _workingId == null
                    ? () => _moderateProject(project,'rejected') : null,
                  icon: const Icon(Icons.close), label: const Text('Reject')),
            ]),
          ]))),
    ]);
  }

  Future<void> _toggleAdmin(String id, bool enabled) =>
      _run('role:$id', () async {
        await _db.rpc('engi_set_admin', params: {
          'p_user_id': id, 'p_enabled': enabled,
        });
      });

  Future<void> _togglePermission(
      String id, String permission, bool enabled) =>
      _run('permission:$id:$permission', () async {
        await _db.rpc('engi_set_admin_permission', params: {
          'p_user_id': id, 'p_permission_code': permission, 'p_enabled': enabled,
        });
      });

  Widget _queue(_AdminData data) {
    if (!data.canReview && !data.canApprove && !data.canReject) {
      return const Card(child: Padding(
        padding: EdgeInsets.all(16),
        child: Text('Marketplace review permission is required to view the queue.')));
    }
    if (data.pending.isEmpty) {
      return const Card(child: Padding(
        padding: EdgeInsets.all(16), child: Text('No pending listings.')));
    }
    return Column(children: [
      for (final item in data.pending)
        Card(child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${item['title']}', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            Text('${item['description']}'),
            const SizedBox(height: 6),
            Text('₪${item['price_ils']} · Qty ${item['quantity_available']} · ${item['item_condition']}'),
            const SizedBox(height: 12),
            Wrap(spacing: 10, children: [
              if (data.canApprove)
                FilledButton.icon(
                  onPressed: _workingId == null ? () => _moderate(item,'approved') : null,
                  icon: const Icon(Icons.check), label: const Text('Approve')),
              if (data.canReject)
                OutlinedButton.icon(
                  onPressed: _workingId == null ? () => _moderate(item,'rejected') : null,
                  icon: const Icon(Icons.close), label: const Text('Reject')),
            ]),
          ]),
        )),
    ]);
  }

  Widget _users(_AdminData data) {
    final self = _db.auth.currentUser?.id;
    final roleFor = <String,String>{
      for (final role in data.roles)
        role['user_id'] as String: role['role'] as String
    };
    final grantsFor = <String,Set<String>>{};
    for (final grant in data.grants) {
      (grantsFor[grant['user_id'] as String] ??= <String>{})
          .add(grant['permission_code'] as String);
    }
    return Column(children: [
      for (final person in data.users)
        Card(child: ExpansionTile(
          title: Text('${person['display_name']}'),
          subtitle: Text('${person['id']}', style: Theme.of(context).textTheme.bodySmall),
          childrenPadding: const EdgeInsets.all(12),
          children: [
            if (roleFor[person['id']] == 'owner')
              const ListTile(title: Text('Owner · All permissions')),
            if (person['id'] != self && roleFor[person['id']] != 'owner') ...[
              SwitchListTile(
                title: const Text('Administrator'),
                value: roleFor[person['id']] == 'admin',
                onChanged: _workingId != null ? null
                  : (value) => _toggleAdmin(person['id'] as String, value),
              ),
              if (roleFor[person['id']] == 'admin')
                for (final p in data.permissions)
                  CheckboxListTile(
                    dense: true,
                    title: Text('${p['permission_code']}'),
                    subtitle: Text('${p['description']}'),
                    value: grantsFor[person['id']]?.contains(p['permission_code']) ?? false,
                    onChanged: _workingId != null ? null : (value) =>
                      _togglePermission(person['id'] as String,
                        p['permission_code'] as String, value ?? false),
                  ),
            ],
          ],
        )),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Administration'),
      actions: [IconButton(
        tooltip: 'Refresh',
        onPressed: _workingId == null ? () => setState(_reload) : null,
        icon: const Icon(Icons.refresh),
      )]),
    body: FutureBuilder<_AdminData>(
      future: _data,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          if (snapshot.hasError) {
            return Center(child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Could not load administration: ${snapshot.error}')));
          }
          return const Center(child: CircularProgressIndicator());
        }
        final data = snapshot.data!;
        return ListView(padding: const EdgeInsets.all(20), children: [
          Text('Marketplace moderation',
            style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          _queue(data),
          const SizedBox(height: 28),
          Text('Project moderation',
            style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          _projectQueue(data),
          if (data.isOwner) ...[
            const SizedBox(height: 28),
            Text('Administrators and permissions',
              style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            const Text('Each permission is assigned independently. Changes take effect server-side.'),
            const SizedBox(height: 12),
            _users(data),
          ],
        ]);
      },
    ),
  );
}

class _AdminData {
  const _AdminData({
    required this.isOwner, required this.canReview, required this.canApprove,
    required this.canReject, required this.pending,
    required this.pendingProjects, required this.canReviewProjects,
    required this.canApproveProjects, required this.canRejectProjects,
    required this.users,
    required this.roles, required this.grants, required this.permissions,
  });
  final bool isOwner, canReview, canApprove, canReject;
  final bool canReviewProjects, canApproveProjects, canRejectProjects;
  final List<Map<String,dynamic>> pending, pendingProjects, users, roles, grants, permissions;
}
