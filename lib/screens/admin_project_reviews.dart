import 'admin_section_widgets.dart';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../design_system/design_tokens.dart';
import '../design_system/widgets/engi_page_scroll.dart';
import '../models/hardware_project.dart';
import '../l10n/engi_localization.dart';
import '../services/auth_session.dart';

List<Map<String, dynamic>> _rows(Object? value) =>
    (value as List? ?? []).map((row) => Map<String, dynamic>.from(row as Map)).toList();

/// Clear moderation status without relying on color alone.
class AdminProjectStatusChip extends StatelessWidget {
  const AdminProjectStatusChip({super.key, required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (icon, color) = switch (status) {
      'APPROVED' => (Icons.check_circle_outline, EngiColors.accentDark),
      'PENDING' => (Icons.schedule, const Color(0xFF825510)),
      'REJECTED' => (Icons.cancel_outlined, scheme.error),
      _ => (Icons.edit_note, scheme.onSurfaceVariant),
    };
    return Chip(
      avatar: Icon(icon, size: 18, color: color),
      backgroundColor: color.withValues(alpha: .08),
      side: BorderSide(color: color.withValues(alpha: .35)),
      label: Text(hardwareProjectStatusLabel(status),
        style: TextStyle(color: color, fontWeight: FontWeight.w700)),
    );
  }
}

class AdminProjectReviews extends StatefulWidget {
  const AdminProjectReviews({super.key, this.refreshVersion = 0, this.session, this.pendingCount, this.publishedCount, this.onChanged});
  final AuthSession? session;
  final int refreshVersion;
  final int? pendingCount, publishedCount;
  final VoidCallback? onChanged;

  @override
  State<AdminProjectReviews> createState() => _AdminProjectReviewsState();
}

class _AdminProjectReviewsState extends State<AdminProjectReviews> {
  String _status = 'PENDING';
  int _page = 1;
  late Future<Map<String, dynamic>> _result = _fetch();

  AuthSession get _session => widget.session ?? authSession;

  Future<Map<String, dynamic>> _fetch() => _session.authorizedRequest('GET',
    Uri(path: '/administration/projects', queryParameters: {
      'status': _status, 'page': '$_page', 'limit': '20',
    }).toString());

  void _refresh() {
    setState(() {
      _result = _fetch();
    });
  }

  @override
  void didUpdateWidget(covariant AdminProjectReviews oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshVersion != widget.refreshVersion) _refresh();
  }

  Future<void> _open(Map<String, dynamic> row) async {
    await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) =>
      _AdminProjectDetail(id: row['id'] as String, session: _session)));
    if (mounted) {
      _refresh();
      widget.onChanged?.call();
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    AdminStats(items: [
      AdminStat('Pending review', widget.pendingCount, Icons.fact_check_outlined),
      AdminStat('Published projects', widget.publishedCount, Icons.folder_outlined),
    ]),
    const SizedBox(height: 16),
    AdminSection(title: 'Project moderation', description: 'Review hardware projects and their supporting files before publication.', children: [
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
        Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(
          '${rows.length} ${rows.length == 1 ? 'project' : 'projects'} on this page',
          style: Theme.of(context).textTheme.bodySmall)),
        if (rows.isEmpty) const AdminEmpty(title: 'No projects in this status.',
          description: 'Projects matching the selected status will appear here.', icon: Icons.folder_open_outlined),
        for (final row in rows)
          Card(margin: const EdgeInsets.only(bottom: 12), elevation: 2,
            surfaceTintColor: Colors.transparent, clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
            child: ListTile(
            contentPadding: const EdgeInsets.all(16),
            leading: Container(width: 44, height: 44, decoration: BoxDecoration(
              color: EngiColors.accent.withValues(alpha: .12), borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.precision_manufacturing_outlined, color: EngiColors.accentDark)),
            title: Text('${row['title']}', style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${row['owner']['name']} · ${row['category']['name']}\n'
              '${row['_count']['components']} components · ${row['_count']['media']} media · ${row['_count']['resources']} resources'),
            trailing: const Icon(Icons.chevron_right, color: EngiColors.accentDark),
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
    ]),
  ]);
}

class _AdminProjectDetail extends StatefulWidget {
  const _AdminProjectDetail({required this.id, required this.session});
  final String id;
  final AuthSession session;
  @override
  State<_AdminProjectDetail> createState() => _AdminProjectDetailState();
}

class _AdminProjectDetailState extends State<_AdminProjectDetail> {
  late Future<Map<String, dynamic>> _detail = _fetch();
  bool _busy = false;

  Future<Map<String, dynamic>> _fetch() => widget.session.authorizedRequest('GET',
    '/administration/projects/${Uri.encodeComponent(widget.id)}');

  Future<void> _review(Map<String, dynamic> project, bool approve) async {
    if (_busy) return;
    var reason = '';
    final result = await showDialog<String>(context: context, builder: (context) =>
      StatefulBuilder(builder: (context, update) => AlertDialog(
        title: Text(approve ? 'Approve and publish project?' : 'Reject project?'),
        content: approve ? const Text('This project will become publicly visible.') :
          TextField(maxLength: 500, maxLines: 3,
            decoration: const InputDecoration(labelText: 'Rejection reason'),
            onChanged: (value) => update(() { reason = value; })),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: approve || reason.trim().isNotEmpty
            ? () => Navigator.pop(context, reason.trim()) : null,
            child: Text(approve ? 'Approve' : 'Reject')),
        ],
      )));
    if (result == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.session.authorizedRequest('PATCH',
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
        setState(() { _detail = _fetch(); });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore(Map<String, dynamic> row) async {
    if (_busy || widget.session.user?.role != 'OWNER' || row['canRestore'] != true) return;
    final viewerId = widget.session.user?.id;
    var reason = '';
    final result = await showDialog<String>(context: context, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, update) => AlertDialog(
        title: Text(ctx.isArabic ? 'استعادة نشر المشروع؟' : 'Restore project?'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(ctx.isArabic ? 'سيعود المشروع للظهور للجميع مع محتواه وتفاعلاته. سيتم تسجيل السبب في سجل الإدارة.'
            : 'The project will be public again with its existing content and interactions. Your reason will be recorded in the audit log.'),
          const SizedBox(height: 12),
          TextField(maxLength: 500, maxLines: 3,
            decoration: InputDecoration(labelText: ctx.isArabic ? 'سبب الاستعادة' : 'Restoration reason'),
            onChanged: (value) => update(() => reason = value.trim())),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const EngiText('Cancel')),
          FilledButton(onPressed: reason.isEmpty ? null : () => Navigator.pop(ctx, reason),
            child: Text(ctx.isArabic ? 'استعادة ونشر' : 'Restore & publish')),
        ],
      )));
    if (!mounted || result == null || _busy ||
        widget.session.user?.id != viewerId || widget.session.user?.role != 'OWNER') {
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.session.authorizedRequest('PATCH',
        '/administration/projects/${Uri.encodeComponent(widget.id)}/restore',
        body: {'revision': row['revision'], 'reason': result});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        context.isArabic ? 'تمت استعادة المشروع ونشره.' : 'Project restored and published.')));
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
        final bytes = await widget.session.privateProjectFile(path);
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

  Widget _panel(String title, List<Widget> children, {IconData icon = Icons.description_outlined}) => Card(
    margin: const EdgeInsets.only(bottom: 18), elevation: 2,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
    child: Padding(padding: const EdgeInsets.all(20), child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(width: 38, height: 38, decoration: BoxDecoration(
            color: EngiColors.accent.withValues(alpha: .12), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: EngiColors.accentDark, size: 21)),
          const SizedBox(width: 10),
          Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontFamily: 'EngiSerif', fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 14), ...children,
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
            TextButton(onPressed: () => setState(() { _detail = _fetch(); }), child: const Text('Retry')),
          ]);
        }
        final row = snapshot.data!;
        final project = HardwareProject.fromJson(row);
        final images = _rows(row['media']).where((m) => m['type'] == 'IMAGE').toList();
        final videos = _rows(row['media']).where((m) => m['type'] != 'IMAGE').toList();
        final own = (row['owner'] as Map)['id'] == widget.session.user?.id;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_busy) const LinearProgressIndicator(),
          _panel(project.title, [
            Text('${project.ownerName} · ${project.category.name} · ${hardwareProjectTypeLabel(project.type)}'),
            const SizedBox(height: 8),
            Align(alignment: Alignment.centerLeft, child: AdminProjectStatusChip(status: project.status ?? '')),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              Chip(avatar: const Icon(Icons.memory, size: 17), label: Text('${_rows(row['components']).length} components')),
              Chip(avatar: const Icon(Icons.photo_library_outlined, size: 17), label: Text('${images.length} images')),
              Chip(avatar: const Icon(Icons.play_circle_outline, size: 17), label: Text('${videos.length} videos')),
              Chip(avatar: const Icon(Icons.folder_open, size: 17), label: Text('${_rows(row['resources']).length} resources')),
            ]),
            if (project.rejectionReason?.isNotEmpty == true) Padding(
              padding: const EdgeInsets.only(top: 12), child: Text('Reason: ${project.rejectionReason}',
                style: TextStyle(color: Theme.of(context).colorScheme.error))),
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
                subtitle: (part['notes'] ?? '').toString().isEmpty ? null : Text('${part['notes']}')),
          ], icon: Icons.memory),
          _panel('Project images', [
            Wrap(spacing: 12, runSpacing: 12, children: [
              for (final image in images) SizedBox(width: 240, child: Column(
                crossAxisAlignment: CrossAxisAlignment.start, children: [
                  AspectRatio(aspectRatio: 16 / 10, child: _ReviewImage(
                    key: ValueKey(image['id']), session: widget.session, path: '/projects/${widget.id}/private-images/${image['id']}')),
                  if (image['isCover'] == true) const Padding(padding: EdgeInsets.only(top: 6),
                    child: Text('Cover image', style: TextStyle(color: EngiColors.accentDark, fontWeight: FontWeight.w700))),
                ])),
            ]),
          ], icon: Icons.photo_library_outlined),
          _panel('Demo videos & resources', [
            if (videos.isEmpty && _rows(row['resources']).isEmpty) const Text('No additional files.'),
            for (final video in videos) _mediaTile(video, video: true),
            for (final resource in _rows(row['resources'])) _mediaTile(resource, video: false),
          ], icon: Icons.folder_open),
          if (row['canRestore'] == true && widget.session.user?.role == 'OWNER')
            _panel(context.isArabic ? 'استعادة المشروع' : 'Restore project', [
              Text(context.isArabic ? 'هذا المشروع أُخفي بعد مراجعة بلاغ. يمكن لمالك المنصة استعادة نشره.'
                : 'This project was unpublished after a report review. The platform owner can restore its publication.'),
              const SizedBox(height: 12),
              Align(alignment: AlignmentDirectional.centerStart, child: FilledButton.icon(
                onPressed: _busy ? null : () => _restore(row),
                icon: const Icon(Icons.restore), label: Text(context.isArabic ? 'استعادة ونشر' : 'Restore & publish'))),
            ], icon: Icons.restore),
          if (project.status == 'PENDING') _panel('Moderation decision', [
            if (own) const Text('You cannot review your own project. Sign in with another moderator account.')
            else ...[
              const Text('Review the project information and supporting files before making a decision.'),
              const SizedBox(height: 14),
              Wrap(spacing: 12, runSpacing: 8, children: [
                FilledButton.icon(onPressed: _busy ? null : () => _review(row, true),
                  style: FilledButton.styleFrom(backgroundColor: EngiColors.accentDark, foregroundColor: Colors.white),
                  icon: const Icon(Icons.check), label: const Text('Approve & publish')),
                OutlinedButton.icon(onPressed: _busy ? null : () => _review(row, false),
                  style: OutlinedButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                  icon: const Icon(Icons.close), label: const Text('Reject project')),
              ]),
            ],
          ], icon: Icons.fact_check_outlined),
        ]);
      })),
  );
}

class _ReviewImage extends StatefulWidget {
  const _ReviewImage({super.key, required this.path, required this.session});
  final String path;
  final AuthSession session;
  @override
  State<_ReviewImage> createState() => _ReviewImageState();
}

class _ReviewImageState extends State<_ReviewImage> {
  late final Future<Uint8List> _bytes = widget.session.privateProjectImage(widget.path);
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
