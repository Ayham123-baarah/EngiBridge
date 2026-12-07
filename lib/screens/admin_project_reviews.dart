import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../design_system/design_tokens.dart';
import '../design_system/widgets/engi_page_scroll.dart';
import '../models/hardware_project.dart';
import '../services/auth_session.dart';

List<Map<String, dynamic>> _rows(Object? value) =>
    (value as List? ?? []).map((row) => Map<String, dynamic>.from(row as Map)).toList();

class AdminProjectReviews extends StatefulWidget {
  const AdminProjectReviews({super.key, this.refreshVersion = 0});
  final int refreshVersion;

  @override
  State<AdminProjectReviews> createState() => _AdminProjectReviewsState();
}

class _AdminProjectReviewsState extends State<AdminProjectReviews> {
  String _status = 'PENDING';
  int _page = 1;
  late Future<Map<String, dynamic>> _result = _fetch();

  Future<Map<String, dynamic>> _fetch() => authSession.authorizedRequest('GET',
    Uri(path: '/administration/projects', queryParameters: {
      'status': _status, 'page': '$_page', 'limit': '20',
    }).toString());

  void _refresh() => setState(() => _result = _fetch());

  @override
  void didUpdateWidget(covariant AdminProjectReviews oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshVersion != widget.refreshVersion) _refresh();
  }

  Future<void> _open(Map<String, dynamic> row) async {
    await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) =>
      _AdminProjectDetail(id: row['id'] as String)));
    if (mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    const Text('Review hardware projects and their supporting files before publication.'),
    const SizedBox(height: 16),
    Align(alignment: Alignment.centerLeft, child: Wrap(spacing: 8, runSpacing: 8, children: [
      for (final status in ['PENDING', 'APPROVED', 'REJECTED'])
        ChoiceChip(label: Text(hardwareProjectStatusLabel(status)), selected: _status == status,
          onSelected: (_) => setState(() { _status = status; _page = 1; _result = _fetch(); })),
    ])),
    const SizedBox(height: 16),
    FutureBuilder<Map<String, dynamic>>(future: _result, builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) return const LinearProgressIndicator();
      if (snapshot.hasError || !snapshot.hasData) {
        return Column(children: [
          Text('Could not load projects: ${snapshot.error ?? ''}'),
          TextButton(onPressed: _refresh, child: const Text('Retry')),
        ]);
      }
      final rows = _rows(snapshot.data!['items']);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (rows.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(24),
          child: Center(child: Text('No projects in this status.')))),
        for (final row in rows)
          Card(margin: const EdgeInsets.only(bottom: 10), child: ListTile(
            contentPadding: const EdgeInsets.all(16),
            leading: const Icon(Icons.precision_manufacturing_outlined, color: EngiColors.accentDark),
            title: Text('${row['title']}', style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${row['owner']['name']} · ${row['category']['name']}\n'
              '${row['_count']['components']} components · ${row['_count']['media']} media · ${row['_count']['resources']} resources'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _open(row),
          )),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(tooltip: 'Previous page', onPressed: _page > 1
            ? () => setState(() { _page--; _result = _fetch(); }) : null, icon: const Icon(Icons.chevron_left)),
          Text('Page $_page'),
          IconButton(tooltip: 'Next page', onPressed: snapshot.data!['hasMore'] == true
            ? () => setState(() { _page++; _result = _fetch(); }) : null, icon: const Icon(Icons.chevron_right)),
        ]),
      ]);
    }),
  ]);
}

class _AdminProjectDetail extends StatefulWidget {
  const _AdminProjectDetail({required this.id});
  final String id;
  @override
  State<_AdminProjectDetail> createState() => _AdminProjectDetailState();
}

class _AdminProjectDetailState extends State<_AdminProjectDetail> {
  late Future<Map<String, dynamic>> _detail = _fetch();
  bool _busy = false;

  Future<Map<String, dynamic>> _fetch() => authSession.authorizedRequest('GET',
    '/administration/projects/${Uri.encodeComponent(widget.id)}');

  Future<void> _review(Map<String, dynamic> project, bool approve) async {
    final reason = TextEditingController();
    final result = await showDialog<String>(context: context, builder: (context) =>
      StatefulBuilder(builder: (context, update) => AlertDialog(
        title: Text(approve ? 'Approve and publish project?' : 'Reject project?'),
        content: approve ? const Text('This project will become publicly visible.') :
          TextField(controller: reason, maxLength: 500, maxLines: 3,
            decoration: const InputDecoration(labelText: 'Rejection reason'),
            onChanged: (_) => update(() {})),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: approve || reason.text.trim().isNotEmpty
            ? () => Navigator.pop(context, reason.text.trim()) : null,
            child: Text(approve ? 'Approve' : 'Reject')),
        ],
      )));
    reason.dispose();
    if (result == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await authSession.authorizedRequest('PATCH',
        '/administration/projects/${Uri.encodeComponent(widget.id)}/review', body: {
          'status': approve ? 'APPROVED' : 'REJECTED',
          'revision': project['revision'],
          if (!approve) 'rejectionReason': result,
        });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        approve ? 'Project published.' : 'Project rejected.')));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
        setState(() => _detail = _fetch());
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _file(Map<String, dynamic> row, {required bool video}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final external = row['externalUrl'];
      if (external is String && external.isNotEmpty) {
        final uri = Uri.tryParse(external);
        if (uri == null || uri.scheme != 'https' || uri.host.isEmpty || uri.userInfo.isNotEmpty ||
            !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
          throw const AuthApiException('Could not open resource link.');
        }
      } else {
        final kind = video ? 'private-videos' : 'private-resources';
        final path = '/projects/${widget.id}/$kind/${row['id']}';
        final filename = video ? 'project-video.mp4' : 'project-resource.pdf';
        final bytes = await authSession.privateProjectFile(path);
        if (!mounted) return;
        final file = XFile.fromData(bytes, name: filename,
          mimeType: video ? 'video/mp4' : 'application/pdf');
        if (kIsWeb) {
          await file.saveTo(filename);
        } else {
          final location = await getSaveLocation(suggestedName: filename);
          if (location != null && mounted) await file.saveTo(location.path);
        }
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _panel(String title, List<Widget> children) => Card(
    margin: const EdgeInsets.only(bottom: 16),
    child: Padding(padding: const EdgeInsets.all(20), child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 12), ...children,
      ],
    )),
  );

  Widget _mediaTile(Map<String, dynamic> row, {required bool video}) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(video ? Icons.play_circle_outline : Icons.picture_as_pdf_outlined),
    title: Text('${row['title'] ?? (row['type'] == 'YOUTUBE' ? 'YouTube video' : 'Demo video')}'),
    subtitle: Text('${row['type']}'),
    trailing: IconButton(tooltip: row['externalUrl'] != null ? 'Open link' : 'Download file',
      icon: Icon(row['externalUrl'] != null ? Icons.open_in_new : Icons.download),
      onPressed: _busy ? null : () => _file(row, video: video)),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Review hardware project')),
    body: EngiPageScroll(maxWidth: 1100, padding: const EdgeInsets.all(24), child:
      FutureBuilder<Map<String, dynamic>>(future: _detail, builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError || !snapshot.hasData) {
          return Column(children: [
            Text('Project unavailable: ${snapshot.error ?? ''}'),
            TextButton(onPressed: () => setState(() => _detail = _fetch()), child: const Text('Retry')),
          ]);
        }
        final row = snapshot.data!;
        final project = HardwareProject.fromJson(row);
        final images = _rows(row['media']).where((m) => m['type'] == 'IMAGE').toList();
        final videos = _rows(row['media']).where((m) => m['type'] != 'IMAGE').toList();
        final own = (row['owner'] as Map)['id'] == authSession.user?.id;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_busy) const LinearProgressIndicator(),
          _panel(project.title, [
            Text('${project.ownerName} · ${project.category.name} · ${hardwareProjectTypeLabel(project.type)}'),
            const SizedBox(height: 8),
            Text(hardwareProjectStatusLabel(project.status ?? '')),
            if (project.rejectionReason?.isNotEmpty == true) Text('Reason: ${project.rejectionReason}'),
            const SizedBox(height: 12),
            for (final field in [
              ('Summary', project.shortDescription), ('Description', project.description),
              ('Problem', project.problem), ('Solution', project.solution),
              ('University', project.university), ('Processor', project.processor),
              ('Technologies', project.technologies.join(', ')),
              ('Estimated cost (ILS)', project.estimatedBuildCostIls?.toString() ?? ''),
            ])
              if (field.$2.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(field.$1, style: const TextStyle(fontWeight: FontWeight.bold)),
                  SelectableText(field.$2),
                ])),
          ]),
          _panel('Hardware components', [
            for (final part in _rows(row['components']))
              ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.memory),
                title: Text('${part['componentName']} × ${part['quantity']}'),
                subtitle: Text('${part['notes'] ?? ''}')),
          ]),
          _panel('Project images', [
            Wrap(spacing: 12, runSpacing: 12, children: [
              for (final image in images) SizedBox(width: 240, child: Column(
                crossAxisAlignment: CrossAxisAlignment.start, children: [
                  AspectRatio(aspectRatio: 16 / 10, child: _ReviewImage(
                    key: ValueKey(image['id']), path: '/projects/${widget.id}/private-images/${image['id']}')),
                  if (image['isCover'] == true) const Text('Cover image'),
                ])),
            ]),
          ]),
          _panel('Demo videos & resources', [
            if (videos.isEmpty && _rows(row['resources']).isEmpty) const Text('No additional files.'),
            for (final video in videos) _mediaTile(video, video: true),
            for (final resource in _rows(row['resources'])) _mediaTile(resource, video: false),
          ]),
          if (project.status == 'PENDING') _panel('Moderation decision', [
            if (own) const Text('You cannot review your own project. Sign in with another moderator account.')
            else Wrap(spacing: 12, runSpacing: 8, children: [
              FilledButton.icon(onPressed: _busy ? null : () => _review(row, true),
                icon: const Icon(Icons.check), label: const Text('Approve & publish')),
              OutlinedButton.icon(onPressed: _busy ? null : () => _review(row, false),
                icon: const Icon(Icons.close), label: const Text('Reject project')),
            ]),
          ]),
        ]);
      })),
  );
}

class _ReviewImage extends StatefulWidget {
  const _ReviewImage({super.key, required this.path});
  final String path;
  @override
  State<_ReviewImage> createState() => _ReviewImageState();
}

class _ReviewImageState extends State<_ReviewImage> {
  late final Future<Uint8List> _bytes = authSession.privateProjectImage(widget.path);
  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(future: _bytes, builder: (context, snapshot) {
    if (snapshot.hasData) {
      return InkWell(
        onTap: () => showDialog<void>(context: context, builder: (_) => Dialog(
          child: InteractiveViewer(child: Image.memory(snapshot.data!, fit: BoxFit.contain)))),
        child: ClipRRect(borderRadius: BorderRadius.circular(8),
          child: Image.memory(snapshot.data!, fit: BoxFit.cover)));
    }
    if (snapshot.hasError) return const Center(child: Text('Image unavailable'));
    return const Center(child: CircularProgressIndicator());
  });
}
