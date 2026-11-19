// ARCHIVED: former Supabase implementation, retained for migration reference.
// Not part of the active Flutter application.
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

/// Shared project gallery: only approved projects appear publicly, while
/// authors can see their own pending/rejected submissions.
class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key});

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  final _db = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _projects;
  bool _showMine = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() => _projects = _fetch();

  Future<List<Map<String, dynamic>>> _fetch() async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) return [];
    final response = _showMine
        ? await _db.from('project_submissions').select(
            'id,title,description,technologies,repository_url,status,rejection_reason')
            .eq('author_id', uid).order('created_at', ascending: false)
        : await _db.from('project_submissions').select(
            'id,title,description,technologies,repository_url,status,rejection_reason')
            .eq('status', 'approved').order('created_at', ascending: false);
    return List<Map<String,dynamic>>.from(response);
  }

  Future<void> _addProject() async {
    final added = await showDialog<bool>(
      context: context,
      builder: (_) => _AddProjectDialog(db: _db),
    );
    if (!mounted || added != true) return;
    setState(() {
      _showMine = true;
      _refresh();
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Project submitted for review.')));
  }

  Future<void> _openRepository(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https') return;
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open repository link.')));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(22),
    children: [
      Wrap(alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12, runSpacing: 12,
        children: [
          Text('Engineering Projects',
            style: Theme.of(context).textTheme.headlineMedium),
          FilledButton.icon(onPressed: _addProject,
            icon: const Icon(Icons.add), label: const Text('Publish a project')),
        ]),
      const SizedBox(height: 12),
      SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: false, label: Text('Explore approved')),
          ButtonSegment(value: true, label: Text('My submissions')),
        ],
        selected: {_showMine},
        onSelectionChanged: (choice) => setState(() {
          _showMine = choice.first;
          _refresh();
        })),
      const SizedBox(height: 16),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: _projects,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            if (snapshot.hasError) {
              return Column(children: [
                const Text('Could not load projects.'),
                TextButton(onPressed: () => setState(_refresh),
                  child: const Text('Retry')),
              ]);
            }
            return const Padding(padding: EdgeInsets.all(30),
              child: Center(child: CircularProgressIndicator()));
          }
          final projects = snapshot.data!;
          if (projects.isEmpty) {
            return Padding(padding: const EdgeInsets.all(16),
              child: Text(_showMine
                ? 'No submissions yet. Add your first project.'
                : 'No approved projects yet.'));
          }
          return Column(children: [
            for (final project in projects)
              Card(child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(spacing: 12, runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text('${project['title']}',
                          style: Theme.of(context).textTheme.titleLarge),
                        if (_showMine)
                          Chip(label: Text('${project['status']}'.toUpperCase())),
                      ]),
                    const SizedBox(height: 6),
                    Text('${project['description']}'),
                    if (project['technologies'] != null &&
                        '${project['technologies']}'.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text('Technologies: ${project['technologies']}'),
                    ],
                    if (_showMine && project['status'] == 'rejected' &&
                        project['rejection_reason'] != null) ...[
                      const SizedBox(height: 8),
                      Text('Reason: ${project['rejection_reason']}',
                        style: TextStyle(color: Theme.of(context).colorScheme.error)),
                    ],
                    if (project['repository_url'] != null) ...[
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: () => _openRepository(
                          '${project['repository_url']}'),
                        icon: const Icon(Icons.open_in_new),
                        label: const Text('Repository')),
                    ],
                  ],
                ),
              )),
          ]);
        }),
    ],
  );
}

class _AddProjectDialog extends StatefulWidget {
  const _AddProjectDialog({required this.db});
  final SupabaseClient db;

  @override
  State<_AddProjectDialog> createState() => _AddProjectDialogState();
}

class _AddProjectDialogState extends State<_AddProjectDialog> {
  final _key = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _technologies = TextEditingController();
  final _url = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _technologies.dispose();
    _url.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving || !_key.currentState!.validate()) return;
    final uid = widget.db.auth.currentUser?.id;
    if (uid == null) return;
    setState(() { _saving = true; _error = null; });
    try {
      await widget.db.from('project_submissions').insert({
        'author_id': uid,
        'title': _title.text.trim(),
        'description': _description.text.trim(),
        'technologies': _technologies.text.trim(),
        'repository_url': _url.text.trim().isEmpty ? null : _url.text.trim(),
      });
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not submit. Try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Submit engineering project'),
    content: SizedBox(width: 480,
      child: SingleChildScrollView(child: Form(
        key: _key,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextFormField(controller: _title, maxLength: 160,
            decoration: const InputDecoration(labelText: 'Project title'),
            validator: (v) => (v ?? '').trim().length < 5
              ? 'Use at least 5 characters' : null),
          TextFormField(controller: _description, minLines: 3, maxLines: 6,
            maxLength: 8000,
            decoration: const InputDecoration(labelText: 'Description'),
            validator: (v) => (v ?? '').trim().length < 20
              ? 'Use at least 20 characters' : null),
          TextFormField(controller: _technologies, maxLength: 500,
            decoration: const InputDecoration(
              labelText: 'Technologies (optional)')),
          TextFormField(controller: _url, maxLength: 1000,
            decoration: const InputDecoration(labelText: 'HTTPS repository URL (optional)'),
            validator: (v) {
              final input = (v ?? '').trim();
              if (input.isEmpty) return null;
              final uri = Uri.tryParse(input);
              return uri?.scheme == 'https' && uri?.host.isNotEmpty == true
                ? null : 'Use a valid HTTPS URL';
            }),
          if (_error != null)
            Text(_error!, style: TextStyle(
              color: Theme.of(context).colorScheme.error)),
          const SizedBox(height: 8),
          const Text('Your project will be visible after admin approval.'),
        ]),
      ))),
    actions: [
      TextButton(onPressed: _saving ? null : () => Navigator.pop(context),
        child: const Text('Cancel')),
      FilledButton(onPressed: _saving ? null : _submit,
        child: _saving ? const SizedBox(width: 18, height: 18,
          child: CircularProgressIndicator(strokeWidth: 2))
          : const Text('Submit')),
    ],
  );
}
