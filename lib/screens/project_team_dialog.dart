import 'package:flutter/material.dart';
import '../services/auth_session.dart';
import '../services/hardware_projects_repository.dart';

Future<bool?> showProjectTeamDialog(BuildContext context, HardwareProjectsRepository repository, String projectId) =>
  showDialog<bool>(context: context, barrierDismissible: false,
    builder: (_) => _ProjectTeamDialog(repository: repository, projectId: projectId));

Future<bool?> showProjectInvitationsDialog(BuildContext context, HardwareProjectsRepository repository) =>
  showDialog<bool>(context: context, barrierDismissible: false,
    builder: (_) => _ProjectTeamDialog(repository: repository));

class _ProjectTeamDialog extends StatefulWidget {
  const _ProjectTeamDialog({required this.repository, this.projectId});
  final HardwareProjectsRepository repository;
  final String? projectId;

  @override
  State<_ProjectTeamDialog> createState() => _ProjectTeamDialogState();
}

class _ProjectTeamDialogState extends State<_ProjectTeamDialog> {
  final _email = TextEditingController();
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true, _busy = false, _changed = false;
  String? _error;
  bool get _manage => widget.projectId != null;
  HardwareProjectsRepository get _repo => widget.repository;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  String _message(Object error) => error is AuthApiException
    ? error.message : 'Unable to complete the request. Please retry.';

  Future<void> _load() async {
    try {
      final rows = _manage ? await _repo.team(widget.projectId!) : await _repo.invitations();
      if (mounted) setState(() { _rows = rows; _error = null; });
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _mutate(Future<void> Function() action) async {
    if (_busy || _loading) return;
    setState(() { _busy = true; _error = null; });
    try {
      await action();
      if (!mounted) return;
      setState(() => _changed = true);
      await _load();
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _invite() async {
    final email = _email.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = 'Enter your teammate’s registered email address.');
      return;
    }
    await _mutate(() async {
      await _repo.inviteMember(widget.projectId!, email);
      if (mounted) _email.clear();
    });
  }

  Future<void> _leave(String id) async {
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Leave project team?'),
      content: const Text('Your name will no longer appear on this project or in your public portfolio.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Leave team')),
      ],
    ));
    if (confirmed == true && mounted) await _mutate(() => _repo.leaveTeam(id));
  }

  Widget _member(Map<String, dynamic> row) {
    final user = row['user'] as Map?;
    final status = row['status'] as String;
    final id = row['id'] as String;
    return Card(child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [
      const CircleAvatar(child: Icon(Icons.person_outline)),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(user?['name']?.toString() ?? 'Member', style: const TextStyle(fontWeight: FontWeight.w700)),
        Text(switch (status) { 'ACCEPTED' => 'Accepted · Co-author', 'DECLINED' => 'Declined or left', _ => 'Invitation pending' }),
      ])),
      if (status == 'PENDING') IconButton(tooltip: 'Cancel invitation', onPressed: _busy ? null :
        () => _mutate(() => _repo.cancelInvitation(widget.projectId!, id)), icon: const Icon(Icons.close)),
    ])));
  }

  Widget _invitation(Map<String, dynamic> row) {
    final project = row['project'] as Map;
    final owner = project['owner'] as Map;
    final id = row['id'] as String;
    final pending = row['status'] == 'PENDING';
    return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(project['title'].toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 5),
        Text('Invited by ${owner['name']}'),
        Text(pending ? 'Pending invitation' : project['status'] == 'APPROVED' ? 'Accepted · Published' : 'Accepted · Not published yet'),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (pending) ...[
            FilledButton(onPressed: _busy ? null : () => _mutate(() => _repo.respondInvitation(id, true)), child: const Text('Accept')),
            OutlinedButton(onPressed: _busy ? null : () => _mutate(() => _repo.respondInvitation(id, false)), child: const Text('Decline')),
          ] else OutlinedButton(onPressed: _busy ? null : () => _leave(id), child: const Text('Leave team')),
        ]),
      ],
    )));
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      title: Row(children: [
        Expanded(child: Text(_manage ? 'Project team' : 'Project invitations')),
        IconButton(tooltip: 'Refresh invitations', onPressed: _busy || _loading ? null : () {
          setState(() => _loading = true);
          _load();
        }, icon: const Icon(Icons.refresh)),
      ]),
      content: SizedBox(width: 560, child: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(_manage
            ? 'Individual projects need no teammates. Invite registered members by email to share authorship. Only accepted members appear publicly.'
            : 'Accept an invitation to share authorship. Published projects will appear in your profile and My projects.'),
          if (_manage) ...[
            const SizedBox(height: 16),
            Text(_rows.any((row) => row['status'] == 'ACCEPTED' || row['status'] == 'PENDING')
              ? 'Team project' : 'Individual project', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            const ListTile(leading: CircleAvatar(child: Icon(Icons.person_outline)),
              title: Text('You'), subtitle: Text('Project owner')),
            const SizedBox(height: 8),
            TextField(controller: _email, enabled: !_busy, keyboardType: TextInputType.emailAddress,
              maxLength: 254, decoration: const InputDecoration(labelText: 'Teammate’s registered email')),
            Align(alignment: Alignment.centerRight, child: FilledButton.icon(
              onPressed: _busy || _loading ? null : _invite, icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Send invitation'))),
          ],
          const SizedBox(height: 12),
          if (_loading || _busy) const LinearProgressIndicator(minHeight: 2),
          if (_error != null) Padding(padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          if (!_loading && _rows.isEmpty && _error == null)
            Padding(padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(_manage ? 'No team members or invitations yet.' : 'No project invitations or memberships yet.')),
          for (final row in _rows) if (_manage) _member(row) else _invitation(row),
        ],
      ))),
      actions: [TextButton(onPressed: _busy ? null : () => Navigator.pop(context, _changed), child: const Text('Done'))],
    ),
  );
}
