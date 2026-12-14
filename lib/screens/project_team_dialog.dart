import '../l10n/engi_localization.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import '../models/profile_identity.dart';
import '../design_system/widgets/profile_identity_header.dart';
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
  List<Map<String, dynamic>> _results = [];
  Map<String, dynamic>? _selected;
  bool _searching = false, _searched = false;
  int _searchVersion = 0;
  Timer? _debounce;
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
    _debounce?.cancel();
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

  void _searchChanged(String value) {
    _debounce?.cancel();
    final version = ++_searchVersion;
    setState(() { _selected = null; _results = []; _searching = false; _searched = false; _error = null; });
    final query = value.trim();
    if (query.isEmpty || query == '@' || query.length > 80 || (query.contains('@') && !query.startsWith('@'))) return;
    _debounce = Timer(const Duration(milliseconds: 300), () => _search(query, version));
  }

  Future<void> _search(String query, int version) async {
    if (!mounted || version != _searchVersion) return;
    setState(() { _searching = true; _searched = true; });
    try {
      final rows = await _repo.searchMembers(query);
      if (mounted && version == _searchVersion) setState(() => _results = rows);
    } catch (e) {
      if (mounted && version == _searchVersion) setState(() => _error = _message(e));
    } finally {
      if (mounted && version == _searchVersion) setState(() => _searching = false);
    }
  }

  Future<void> _invite() async {
    final selected = _selected;
    final email = _email.text.trim();
    if (selected == null && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() => _error = 'Select a member from the search results.');
      return;
    }
    await _mutate(() async {
      if (selected != null) {
        await _repo.inviteUser(widget.projectId!, selected['id'] as String);
      } else {
        await _repo.inviteMember(widget.projectId!, email);
      }
      if (mounted) {
        _debounce?.cancel();
        _searchVersion++;
        _email.clear();
        setState(() { _selected = null; _results = []; _searched = false; _searching = false; });
      }
    });
  }

  Widget _avatar(Map? user, {String fallback = 'Member'}) => ProfileAvatar(
    name: user?['name']?.toString() ?? fallback,
    url: ProfileIdentity.mediaUrl(user?['avatarUrl']), radius: 20);

  String _handle(Map? user) {
    final name = user?['username']?.toString() ?? '';
    return name.isEmpty ? '' : '@$name';
  }

  Future<void> _leave(String id) async {
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const EngiText('Leave project team?'),
      content: const EngiText('Your name will no longer appear on this project or in your public portfolio.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const EngiText('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const EngiText('Leave team')),
      ],
    ));
    if (confirmed == true && mounted) await _mutate(() => _repo.leaveTeam(id));
  }

  Future<void> _removeMember(String id) async {
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(context.isArabic ? 'إزالة عضو الفريق؟' : 'Remove team member?'),
      content: Text(context.isArabic ? 'لن يظهر العضو ضمن مؤلفي المشروع.' : 'This member will no longer be listed as a co-author.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const EngiText('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(context.isArabic ? 'إزالة' : 'Remove')),
      ],
    ));
    if (confirmed == true && mounted) await _mutate(() => _repo.removeMember(widget.projectId!, id));
  }

  Widget _member(Map<String, dynamic> row) {
    final user = row['user'] as Map?;
    final status = row['status'] as String;
    final id = row['id'] as String;
    return Card(child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [
      _avatar(user),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(user?['name']?.toString() ?? 'Member', style: const TextStyle(fontWeight: FontWeight.w700)),
        if (_handle(user).isNotEmpty) Text(_handle(user), style: Theme.of(context).textTheme.bodySmall),
        EngiText(switch (status) { 'ACCEPTED' => 'Accepted · Co-author', 'DECLINED' => 'Declined or left', _ => 'Invitation pending' }),
      ])),
      if (status == 'PENDING') IconButton(tooltip: context.tr('Cancel invitation'), onPressed: _busy ? null :
        () => _mutate(() => _repo.cancelInvitation(widget.projectId!, id)), icon: const Icon(Icons.close)),
      if (status == 'ACCEPTED') IconButton(tooltip: context.isArabic ? 'إزالة عضو الفريق' : 'Remove team member',
        onPressed: _busy ? null : () => _removeMember(id), icon: const Icon(Icons.person_remove_outlined)),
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
        Row(children: [_avatar(owner), const SizedBox(width: 10), Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Invited by ${owner['name']}'),
            if (_handle(owner).isNotEmpty) Text(_handle(owner), style: Theme.of(context).textTheme.bodySmall),
          ]))]),
        EngiText(pending ? 'Pending invitation' : project['status'] == 'APPROVED' ? 'Accepted · Published' : 'Accepted · Not published yet'),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (pending) ...[
            FilledButton(onPressed: _busy ? null : () => _mutate(() => _repo.respondInvitation(id, true)), child: const EngiText('Accept')),
            OutlinedButton(onPressed: _busy ? null : () => _mutate(() => _repo.respondInvitation(id, false)), child: const EngiText('Decline')),
          ] else OutlinedButton(onPressed: _busy ? null : () => _leave(id), child: const EngiText('Leave team')),
        ]),
      ],
    )));
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      title: Row(children: [
        Expanded(child: EngiText(_manage ? 'Project team' : 'Project invitations')),
        IconButton(tooltip: context.tr('Refresh invitations'), onPressed: _busy || _loading ? null : () {
          setState(() => _loading = true);
          _load();
        }, icon: const Icon(Icons.refresh)),
      ]),
      content: SizedBox(width: 560, child: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          EngiText(_manage
            ? 'Individual projects need no teammates. Find teammates by name or username to share authorship. Only accepted members appear publicly.'
            : 'Accept an invitation to share authorship. Published projects will appear in your profile and My projects.'),
          if (_manage) ...[
            const SizedBox(height: 16),
            EngiText(_rows.any((row) => row['status'] == 'ACCEPTED' || row['status'] == 'PENDING')
              ? 'Team project' : 'Individual project', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final row in _rows.where((row) => row['status'] == 'OWNER'))
              ListTile(leading: _avatar(row['user'] as Map?, fallback: 'You'),
                title: Text((row['user'] as Map?)?['name']?.toString() ?? 'You'),
                subtitle: Text(['Project owner', _handle(row['user'] as Map?)].where((s) => s.isNotEmpty).join(' · '))),
            if (!_rows.any((row) => row['status'] == 'OWNER'))
              const ListTile(leading: ProfileAvatar(name: 'You', radius: 20),
                title: EngiText('You'), subtitle: EngiText('Project owner')),
            const SizedBox(height: 8),
            TextField(controller: _email, enabled: !_busy,
              onChanged: _searchChanged,
              maxLength: 254, decoration: InputDecoration(
                labelText: context.tr('Search name or @username'), counterText: '',
                prefixIcon: const Icon(Icons.search), helperText: context.tr('You can also enter a registered email.'))),
            if (_searching) const LinearProgressIndicator(minHeight: 2),
            if (_searched && !_searching && _results.isEmpty && _error == null)
              const Padding(padding: EdgeInsets.all(8), child: EngiText('No matching members.')),
            if (_selected != null)
              ListTile(leading: _avatar(_selected), title: Text(_selected!['name'].toString()),
                subtitle: Text(_handle(_selected)),
                trailing: IconButton(tooltip: 'Clear selection', onPressed: _busy ? null : () {
                  _email.clear(); _searchChanged('');
                }, icon: const Icon(Icons.close)))
            else for (final user in _results)
              ListTile(leading: _avatar(user), title: Text(user['name'].toString()),
                subtitle: Text(_handle(user)), trailing: const Icon(Icons.person_add_alt_1),
                onTap: _busy ? null : () => setState(() => _selected = user)),
            const SizedBox(height: 8),
            Align(alignment: Alignment.centerRight, child: FilledButton.icon(
              onPressed: _busy || _loading ? null : _invite, icon: const Icon(Icons.person_add_alt_1),
              label: const EngiText('Send invitation'))),
          ],
          const SizedBox(height: 12),
          if (_loading || _busy) const LinearProgressIndicator(minHeight: 2),
          if (_error != null) Padding(padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          if (!_loading && !_rows.any((row) => row['status'] != 'OWNER') && _error == null)
            Padding(padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(_manage ? 'No team members or invitations yet.' : 'No project invitations or memberships yet.')),
          for (final row in _rows.where((row) => row['status'] != 'OWNER'))
            if (_manage) _member(row) else _invitation(row),
        ],
      ))),
      actions: [TextButton(onPressed: _busy ? null : () => Navigator.pop(context, _changed), child: const EngiText('Done'))],
    ),
  );
}
