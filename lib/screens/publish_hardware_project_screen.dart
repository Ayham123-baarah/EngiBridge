import '../l10n/engi_localization.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import '../design_system/design_tokens.dart';
import '../design_system/widgets/engi_page_scroll.dart';
import '../design_system/widgets/project_part_picker.dart';
import '../models/hardware_project.dart';
import '../services/auth_session.dart';
import '../services/hardware_projects_repository.dart';
import 'project_team_dialog.dart';

class PublishHardwareProjectScreen extends StatefulWidget {
  const PublishHardwareProjectScreen({super.key, required this.repository,
    required this.categories, this.initial, this.modal = false});
  final HardwareProjectsRepository repository;
  final List<HardwareProjectCategory> categories;
  final HardwareProject? initial;
  final bool modal;
  @override
  State<PublishHardwareProjectScreen> createState() => _PublishHardwareProjectScreenState();
}

class _PublishHardwareProjectScreenState extends State<PublishHardwareProjectScreen> {
  static const steps = ['Basic information', 'Project details', 'Hardware components', 'Media & resources', 'Review & submit'];
  static const descriptions = [
    'Give your hardware build an identity.',
    'Explain the engineering behind the build.',
    'Document the parts that make it work.',
    'Show the prototype and share supporting material.',
    'Check your submission before sending it to moderation.',
  ];
  static const icons = [Icons.edit_note, Icons.description_outlined, Icons.memory,
    Icons.perm_media_outlined, Icons.fact_check_outlined];
  final _title = TextEditingController(), _summary = TextEditingController(),
    _university = TextEditingController(), _description = TextEditingController(),
    _problem = TextEditingController(), _solution = TextEditingController(),
    _processor = TextEditingController(), _technologies = TextEditingController(),
    _cost = TextEditingController();
  String _type = 'GRADUATION';
  int? _category;
  String? _id, _savedMetadata, _error, _status, _uploadProgress;
  int _revision = 0, _step = 0, _previousStep = 0;
  bool _busy = false, _initializing = false, _changed = false, _componentsDirty = false, _loadFailed = false;
  List<Map<String, dynamic>> _parts = [], _images = [], _videos = [], _resources = [];
  HardwareProjectsRepository get repo => widget.repository;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial != null) {
      _id = initial.id;
      _initialize();
    }
  }

  @override
  void dispose() {
    for (final c in [_title, _summary, _university, _description, _problem, _solution, _processor, _technologies, _cost]) {
      c.dispose();
    }
    super.dispose();
  }

  void _fill(HardwareProject p) {
    _id = p.id; _revision = p.revision!; _status = p.status;
    _title.text = p.title; _summary.text = p.shortDescription; _type = p.type;
    _category = p.category.id; _university.text = p.university; _description.text = p.description;
    _problem.text = p.problem; _solution.text = p.solution; _processor.text = p.processor;
    _technologies.text = p.technologies.join(', '); _cost.text = p.estimatedBuildCostIls?.toString() ?? '';
    _savedMetadata = jsonEncode(_metadata());
  }

  Future<void> _initialize() async {
    setState(() { _initializing = true; _loadFailed = false; _error = null; });
    try {
      final id = _id!;
      final p = await repo.detail(id, mine: true);
      final results = await Future.wait([
        repo.privateContent(id, '/private-images'),
        repo.privateContent(id, '/private-resources'),
      ]);
      // Components use the separate owner-only route.
      final parts = await repo.ownerComponents(id);
      if (!mounted) return;
      setState(() {
        _fill(p);
        _images = projectRows(results[0]['items']);
        _videos = projectRows(results[1]['videos']);
        _resources = projectRows(results[1]['resources']);
        _parts = parts; _componentsDirty = false;
      });
      if (parts.any((row) => projectPartKey(row) != null)) {
        _restorePartPhotos();
      }
    } catch (e) {
      if (mounted) setState(() { _loadFailed = true; _error = _message(e); });
    } finally {
      if (mounted) setState(() => _initializing = false);
    }
  }

  Future<void> _restorePartPhotos() async {
    try {
      final options = await repo.availableParts();
      if (!mounted) return;
      final photos = {for (final row in options) projectPartKey(row): row['imageUrl']};
      setState(() {
        _parts = [for (final row in _parts)
          {...row, 'imageUrl': row['imageUrl'] ?? photos[projectPartKey(row)]}];
      });
    } catch (_) {
      // A temporary catalog failure must not prevent editing a saved draft.
    }
  }

  List<String> get _tech => _technologies.text.split(',').map((x) => x.trim()).where((x) => x.isNotEmpty).toList();
  Map<String, dynamic> _metadata() => {
    'title': _title.text.trim(), 'type': _type, 'categoryId': _category,
    'shortDescription': _summary.text.trim(), 'university': _university.text.trim(),
    'description': _description.text.trim(), 'problem': _problem.text.trim(),
    'solution': _solution.text.trim(), 'processor': _processor.text.trim(),
    'technologies': _tech, 'estimatedBuildCostIls': num.tryParse(_cost.text.trim()),
  };
  String? _validation({bool complete = false}) {
    if (_title.text.trim().isEmpty) return 'Enter a project title.';
    if (!widget.categories.any((c) => c.id == _category)) return 'Choose an active hardware category.';
    if (_tech.length > 30 || _tech.any((x) => x.length > 80)) return 'Use up to 30 technologies, each up to 80 characters.';
    final cost = _cost.text.trim();
    if (cost.isNotEmpty && (!RegExp(r'^\d{1,10}(\.\d{1,2})?$').hasMatch(cost) ||
        (num.tryParse(cost) ?? -1) > 9999999999.99)) {
      return 'Enter a valid non-negative cost with up to two decimal places.';
    }
    if (complete && (_summary.text.trim().isEmpty || _description.text.trim().isEmpty)) {
      return 'Add both a short summary and a full description.';
    }
    if (complete && _parts.isEmpty) return 'Add at least one hardware component.';
    if (complete && !_images.any((x) => x['isCover'] == true)) return 'Upload at least one image and select a cover.';
    return null;
  }
  String _message(Object e) {
    if (e is AuthApiException) {
      if (e.statusCode == 409) return '${e.message} Reopen the draft from My projects before editing again.';
      return e.message;
    }
    return 'Could not complete the operation. Check your connection and retry.';
  }
  Future<bool> _run(Future<void> Function() action) async {
    if (_busy || _initializing) return false;
    setState(() { _busy = true; _error = null; });
    try { await action(); return true; }
    catch (e) {
      if (mounted) setState(() => _error = _message(e));
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
  void _accept(Map<String, dynamic> response) {
    if (!mounted) return;
    setState(() {
      _revision = response['revision'] as int;
      _status = response['status'] as String? ?? 'DRAFT';
      _changed = true;
    });
  }

  Future<void> _save() async {
    final validation = _validation();
    if (validation != null) throw AuthApiException(validation);
    final body = _metadata();
    final encoded = jsonEncode(body);
    if (_id == null) {
      HardwareProject p;
      try {
        p = await repo.createFullDraft(body);
      } catch (e) {
        throw AuthApiException('${_message(e)} Check My projects before creating another draft.');
      }
      if (!mounted) return;
      setState(() { _id = p.id; _revision = p.revision!; _status = p.status ?? 'DRAFT'; _savedMetadata = encoded; _changed = true; });
    } else if (encoded != _savedMetadata) {
      final response = await repo.mutate(_id!, '', _revision, data: body);
      _accept(response);
      _savedMetadata = encoded;
    }
    if (_componentsDirty && mounted) {
      final response = await repo.mutate(_id!, '/components', _revision, data: {'components': [
        for (final part in _parts) {
          'quantity': part['quantity'], 'notes': part['notes'] ?? '',
          if (part['catalogComponentId'] != null) 'catalogComponentId': part['catalogComponentId']
          else if (part['marketplaceListingId'] != null) 'marketplaceListingId': part['marketplaceListingId']
          else 'componentName': part['componentName'],
        },
      ]});
      _accept(response);
      if (mounted) {
        setState(() {
          final previews = {for (final row in _parts) if (projectPartKey(row) != null) projectPartKey(row): row['imageUrl']};
          _parts = [for (final row in projectRows(response['items']))
            {...row, 'imageUrl': previews[projectPartKey(row)]}];
          _componentsDirty = false;
        });
      }
    }
  }

  bool get _unsaved => (_id == null ? _title.text.isNotEmpty || _summary.text.isNotEmpty || _category != null
      : jsonEncode(_metadata()) != _savedMetadata) || _componentsDirty;

  Future<void> _leave() async {
    if (_busy || _initializing) return;
    if (_unsaved) {
      final choice = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
        title: const EngiText('Leave project editor?'),
        content: const EngiText('Saved steps stay in My projects. Unsaved changes on this page will be discarded.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const EngiText('Keep editing')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const EngiText('Leave')),
        ]));
      if (choice != true || !mounted) return;
    }
    if (mounted) Navigator.pop(context, _changed);
  }

  void _goToStep(int step) {
    if (step == _step || step < 0 || step >= steps.length) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _previousStep = _step;
      _step = step;
      _error = null;
    });
  }

  Future<void> _next({bool exit = false}) async {
    final ok = await _run(_save);
    if (!mounted || !ok) return;
    if (exit) { Navigator.pop(context, true); return; }
    _goToStep(_step + 1);
  }

  Future<void> _submit() async {
    if ((_status == 'APPROVED' || _status == 'PENDING') && !_unsaved) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: EngiText('No changes to submit. Your project status is unchanged.')));
      return;
    }
    final validation = _validation(complete: true);
    if (validation != null) { setState(() => _error = validation); return; }
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const EngiText('Submit for review?'),
      content: const EngiText('Your project will remain private until a moderator approves it.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const EngiText('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const EngiText('Submit')),
      ]));
    if (confirmed != true || !mounted) return;
    final ok = await _run(() async {
      await _save();
      _accept(await repo.mutate(_id!, '/submit', _revision));
    });
    if (!mounted || !ok) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: EngiText('Project submitted for review.')));
    Navigator.pop(context, true);
  }

  Future<void> _part({int? index}) async {
    if (_parts.length >= 100 && index == null) return;
    final rows = await showDialog<List<Map<String, dynamic>>>(context: context,
      builder: (_) => ProjectPartPicker(repository: repo,
        initial: index == null ? null : _parts[index],
        capacity: index == null ? 100 - _parts.length : 1,
        existingKeys: {for (final row in _parts) if (projectPartKey(row) != null) projectPartKey(row)!}
          ..remove(index == null ? null : projectPartKey(_parts[index]))));
    if (!mounted || rows == null || rows.isEmpty) return;
    setState(() {
      if (index == null) { _parts.addAll(rows); } else { _parts[index] = rows.single; }
      _componentsDirty = true;
    });
  }

  void _quantity(int index, int delta) {
    final next = (_parts[index]['quantity'] as int) + delta;
    if (next < 1 || next > 100000) return;
    setState(() {
      _parts[index] = {..._parts[index], 'quantity': next};
      _componentsDirty = true;
    });
  }

  Future<void> _upload(String kind, {String type = 'PDF', String title = ''}) async {
    final extensions = kind == 'image' ? ['jpg', 'jpeg', 'png', 'webp'] : kind == 'video' ? ['mp4'] : ['pdf'];
    final limit = (kind == 'image' ? 25 : kind == 'video' ? 50 : 15) * 1024 * 1024;
    final groups = [XTypeGroup(label: kind, extensions: extensions)];
    await _run(() async {
      List<XFile> files;
      if (kind == 'image') {
        files = await openFiles(acceptedTypeGroups: groups);
      } else {
        final file = await openFile(acceptedTypeGroups: groups);
        files = file == null ? [] : [file];
      }
      if (files.isEmpty || !mounted) return;
      if (kind == 'image' && files.length > 8 - _images.length) {
        throw AuthApiException('You can add up to ${8 - _images.length} more images.');
      }
      for (final file in files) {
        if (await file.length() > limit) {
          throw AuthApiException('${file.name} exceeds the upload size limit.');
        }
      }
      try {
        for (final (index, file) in files.indexed) {
          if (!mounted) return;
          setState(() => _uploadProgress = 'Uploading ${index + 1} of ${files.length}: ${file.name}');
          final bytes = await file.readAsBytes();
          if (bytes.length > limit) {
            throw AuthApiException('${file.name} exceeds the upload size limit.');
          }
          if (!mounted) return;
          final suffix = kind == 'image' ? '/images' : kind == 'video' ? '/videos/upload' : '/resources/pdf';
          final response = await repo.upload(_id!, suffix, _revision, kind == 'image' ? 'image' : 'file',
            file.name, bytes, fields: kind == 'pdf' ? {'title': title, 'type': type} : {});
          _accept(response);
          if (!mounted) return;
          setState(() {
            if (kind == 'image') { _images = projectRows(response['items']); }
            else if (kind == 'video') { _videos.add(Map<String, dynamic>.from(response['item'] as Map)); }
            else { _resources.add(Map<String, dynamic>.from(response['item'] as Map)); }
          });
        }
      } finally {
        if (mounted) setState(() => _uploadProgress = null);
      }
    });
  }

  Future<void> _link({required bool youtube, bool pdf = false}) async {
    final result = await showDialog<Map<String, String>>(context: context,
      builder: (_) => _ResourceDialog(youtube: youtube, pdf: pdf));
    if (!mounted || result == null) return;
    if (pdf) {
      await _upload('pdf', type: result['type']!, title: result['title']!);
      return;
    }
    await _run(() async {
      final response = await repo.mutate(_id!, youtube ? '/videos/youtube' : '/resources/link',
        _revision, method: 'POST', data: result);
      _accept(response);
      if (mounted) setState(() => (youtube ? _videos : _resources).add(Map<String, dynamic>.from(response['item'] as Map)));
    });
  }

  Future<void> _mediaAction(String kind, Map<String, dynamic> item, {bool cover = false}) async {
    await _run(() async {
      final response = await repo.mutate(_id!, '/$kind/${item['id']}/${cover ? 'cover' : 'remove'}', _revision);
      _accept(response);
      if (!mounted) return;
      setState(() {
        if (kind == 'images') { _images = projectRows(response['items']); }
        else { (kind == 'videos' ? _videos : _resources).removeWhere((x) => x['id'] == item['id']); }
      });
    });
  }

  Widget _field(TextEditingController controller, String label, int length, {int lines = 1, String? hint}) =>
    Padding(padding: const EdgeInsets.only(bottom: 12), child: TextField(controller: controller,
      enabled: !_busy, maxLength: length, maxLines: lines,
      decoration: InputDecoration(labelText: context.tr(label), hintText: hint == null ? null : context.tr(hint), alignLabelWithHint: lines > 1)));

  Widget _pair(Widget left, Widget right) => LayoutBuilder(builder: (context, area) {
    if (area.maxWidth < 540) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        left, const SizedBox(height: 12), right,
      ]);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: left), const SizedBox(width: 16), Expanded(child: right),
    ]);
  });

  Future<void> _manageTeam() async {
    if (_id == null) {
      final ok = await _run(_save);
      if (!mounted || !ok) return;
    }
    final changed = await showProjectTeamDialog(context, repo, _id!);
    if (mounted && changed == true) setState(() => _changed = true);
  }

  Widget _basics() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    _field(_title, 'Project title *', 160, hint: 'e.g. Dual head CNC machine'),
    _pair(DropdownButtonFormField<String>(key: ValueKey(_type), initialValue: _type, isExpanded: true,
      decoration: InputDecoration(labelText: context.tr('Project type *')),
      items: ['GRADUATION', 'COURSE', 'PERSONAL'].map((x) => DropdownMenuItem(value: x, child: EngiText(hardwareProjectTypeLabel(x)))).toList(),
      onChanged: _busy ? null : (value) => setState(() => _type = value!)),
    DropdownButtonFormField<int>(key: ValueKey(_category), initialValue: widget.categories.any((c) => c.id == _category) ? _category : null,
      isExpanded: true, decoration: InputDecoration(labelText: context.tr('Hardware category *')),
      items: widget.categories.map((c) => DropdownMenuItem(value: c.id, child: EngiText(c.name, overflow: TextOverflow.ellipsis))).toList(),
      onChanged: _busy ? null : (value) => setState(() => _category = value))),
    const SizedBox(height: 16),
    _field(_university, 'University (optional)', 120),
    _field(_summary, 'Short description *', 300, lines: 3, hint: 'A brief introduction for the project card.'),
    const SizedBox(height: 16),
    const Divider(),
    const EngiText('Project ownership', style: TextStyle(fontWeight: FontWeight.w700)),
    const SizedBox(height: 6),
    const EngiText('Working alone? No invitations are needed. For a team project, invite your registered teammates.'),
    const SizedBox(height: 10),
    Align(alignment: Alignment.centerLeft, child: OutlinedButton.icon(
      onPressed: _busy ? null : _manageTeam,
      icon: const Icon(Icons.group_add_outlined), label: EngiText(_id == null ? 'Save draft & invite teammates' : 'Manage project team'),
    )),
  ]);

  Widget _details() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    _field(_description, 'Full description *', 12000, lines: 6),
    _pair(_field(_problem, 'Problem (optional)', 5000, lines: 4),
      _field(_solution, 'Solution (optional)', 5000, lines: 4)),
    _pair(_field(_processor, 'Controller / processor (optional)', 120),
      _field(_cost, 'Estimated build cost (ILS)', 13)),
    _field(_technologies, 'Technologies (comma-separated)', 2450, lines: 2, hint: 'Arduino, Raspberry Pi, GRBL'),
  ]);

  Widget _components() {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final total = _parts.fold<int>(0, (sum, row) => sum + (row['quantity'] as int));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(alignment: WrapAlignment.spaceBetween, runSpacing: 10, spacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center, children: [
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${_parts.length} component entries · $total units',
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          EngiText('Up to 100 component entries', style: theme.textTheme.bodySmall),
        ]),
        FilledButton.icon(onPressed: _busy || _parts.length >= 100 ? null : () => _part(),
          style: FilledButton.styleFrom(backgroundColor: EngiColors.accentDark, foregroundColor: Colors.white),
          icon: const Icon(Icons.add), label: const EngiText('Add hardware component')),
      ]),
      const SizedBox(height: 16),
      if (_parts.isEmpty)
        Container(padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(14),
            color: EngiColors.accent.withValues(alpha: .06), border: Border.all(color: scheme.outlineVariant)),
          child: Column(children: [
            const Icon(Icons.memory, size: 42, color: EngiColors.accentDark),
            const SizedBox(height: 10),
            EngiText('Build your parts list', style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            const EngiText('Choose multiple parts from the catalog or marketplace, or enter your own.',
              textAlign: TextAlign.center),
          ])),
      for (final (index, row) in _parts.indexed)
        Container(margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: scheme.surface, border: Border.all(color: scheme.outlineVariant),
            borderRadius: BorderRadius.circular(12)),
          child: LayoutBuilder(builder: (context, area) {
            final info = Row(children: [
              ProjectPartPhoto(url: row['imageUrl'] as String?, size: 58),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${row['componentName']}', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                EngiText(projectPartSource(row), style: theme.textTheme.labelSmall?.copyWith(color: EngiColors.accentDark)),
                if ((row['notes'] ?? '').toString().isNotEmpty)
                  Text(row['notes'].toString(), style: theme.textTheme.bodySmall),
              ])),
            ]);
            final controls = Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
              IconButton(tooltip: 'Decrease quantity', onPressed: _busy || row['quantity'] == 1 ? null : () => _quantity(index, -1),
                icon: const Icon(Icons.remove_circle_outline)),
              Text('${row['quantity']}', style: const TextStyle(fontWeight: FontWeight.w700)),
              IconButton(tooltip: 'Increase quantity', onPressed: _busy || row['quantity'] == 100000 ? null : () => _quantity(index, 1),
                icon: const Icon(Icons.add_circle_outline)),
              IconButton(tooltip: 'Edit component', onPressed: _busy ? null : () => _part(index: index), icon: const Icon(Icons.edit_outlined)),
              IconButton(tooltip: 'Remove component', onPressed: _busy ? null : () => setState(() { _parts.removeAt(index); _componentsDirty = true; }),
                icon: const Icon(Icons.close)),
            ]);
            if (area.maxWidth < 440) {
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                info, const SizedBox(height: 8), controls,
              ]);
            }
            return Row(children: [Expanded(child: info), controls]);
          })),
    ]);
  }

  Widget _imageCard(Map<String, dynamic> image) {
    final cover = image['isCover'] == true;
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(width: 168, child: Card(
      key: ValueKey(image['id']), elevation: 1, margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias, surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: cover ? EngiColors.accentDark : scheme.outlineVariant,
          width: cover ? 2 : 1)),
      child: Column(children: [
        SizedBox(height: 106, width: double.infinity, child: Stack(fit: StackFit.expand, children: [
          _PrivateProjectPhoto(repository: repo, path: image['url'] as String),
          if (cover) Positioned(left: 7, top: 7, child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: EngiColors.accentDark, borderRadius: BorderRadius.circular(6)),
            child: const EngiText('Cover', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)))),
        ])),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          IconButton(tooltip: cover ? 'Cover image' : 'Set as cover',
            onPressed: _busy || cover ? null : () => _mediaAction('images', image, cover: true),
            icon: Icon(cover ? Icons.star : Icons.star_border, color: EngiColors.accentDark)),
          IconButton(tooltip: 'Remove image', onPressed: _busy ? null : () => _mediaAction('images', image),
            icon: const Icon(Icons.close)),
        ]),
      ]),
    ));
  }

  Widget _media() {
    final scheme = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _section('Project images', '${_images.length}/8 · Up to 25 MiB each. A cover image is required.'),
      if (_images.isNotEmpty) ...[
        Wrap(spacing: 12, runSpacing: 12, children: [
          for (final image in _images) _imageCard(image),
        ]),
        const SizedBox(height: 16),
      ],
      Material(color: EngiColors.accent.withValues(alpha: .06), borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(14),
            border: Border.all(color: scheme.outlineVariant)),
          child: Column(children: [
            const Icon(Icons.add_photo_alternate_outlined, color: EngiColors.accentDark, size: 32),
            const SizedBox(height: 8),
            EngiText(_images.length >= 8 ? 'Image limit reached' : 'Show your hardware build',
              textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 5),
            const EngiText('JPG, PNG or WebP · Select multiple images at once', textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton.icon(onPressed: _busy || _images.length >= 8 ? null : () => _upload('image'),
              icon: const Icon(Icons.upload_outlined), label: const EngiText('Upload images')),
          ]),
        )),
      const Divider(height: 32),
      _section('Demo videos', '${_videos.length}/2 · MP4 up to 50 MiB or YouTube. Optional.'),
      for (final item in _videos) _resourceTile('videos', item),
      Wrap(spacing: 8, runSpacing: 8, children: [
        OutlinedButton.icon(onPressed: _busy || _videos.length >= 2 ? null : () => _upload('video'),
          icon: const Icon(Icons.video_file_outlined), label: const EngiText('Upload MP4')),
        OutlinedButton.icon(onPressed: _busy || _videos.length >= 2 ? null : () => _link(youtube: true),
          icon: const Icon(Icons.link), label: const EngiText('YouTube link')),
      ]),
      const Divider(height: 32),
      _section('Reports & resources', '${_resources.length}/10 · PDF up to 15 MiB or HTTPS links. Optional.'),
      for (final item in _resources) _resourceTile('resources', item),
      Wrap(spacing: 8, runSpacing: 8, children: [
        OutlinedButton.icon(onPressed: _busy || _resources.length >= 10 ? null : () => _link(youtube: false, pdf: true),
          icon: const Icon(Icons.picture_as_pdf_outlined), label: const EngiText('Upload PDF')),
        OutlinedButton.icon(onPressed: _busy || _resources.length >= 10 ? null : () => _link(youtube: false),
          icon: const Icon(Icons.link), label: const EngiText('Add resource link')),
      ]),
    ]);
  }

  Widget _resourceTile(String kind, Map<String, dynamic> row) {
    final scheme = Theme.of(context).colorScheme;
    return Card(margin: const EdgeInsets.only(bottom: 10), elevation: 0,
      color: scheme.surfaceContainerHighest.withValues(alpha: .35),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .65))),
      child: ListTile(
        leading: Icon(kind == 'videos' ? Icons.play_circle_outline : Icons.description_outlined,
          color: EngiColors.accentDark),
        title: Text((row['title'] ?? (row['type'] == 'YOUTUBE' ? 'YouTube video' : 'Uploaded MP4')).toString()),
        subtitle: Text((row['externalUrl'] ?? row['type']).toString(), maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: IconButton(tooltip: 'Remove resource', onPressed: _busy ? null : () => _mediaAction(kind, row),
          icon: const Icon(Icons.close)),
      ));
  }

  Widget _section(String title, String description) => Padding(padding: const EdgeInsets.only(bottom: 12), child: Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      EngiText(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 4), EngiText(description, style: Theme.of(context).textTheme.bodySmall),
    ]));

  Widget _reviewReadiness() {
    final ready = _validation(complete: true) == null;
    final scheme = Theme.of(context).colorScheme;
    final color = ready ? EngiColors.accentDark : scheme.error;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: .30)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(ready ? Icons.check_circle_outline : Icons.info_outline, color: color),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          EngiText(ready ? 'Ready for review' : 'Required information is missing',
            style: TextStyle(color: color, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(ready ? 'All required project information is provided.'
            : 'Complete the missing requirements before submitting. You can still save your draft.'),
        ])),
      ]),
    );
  }

  Widget _review() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    _reviewReadiness(),
    const SizedBox(height: 18),
    Text(_title.text, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontFamily: 'EngiSerif')),
    const SizedBox(height: 6),
    Text('${hardwareProjectTypeLabel(_type)} · ${widget.categories.where((c) => c.id == _category).firstOrNull?.name ?? 'No category'}'),
    const SizedBox(height: 16),
    for (final pair in [('Summary', _summary.text), ('Description', _description.text), ('Problem', _problem.text),
      ('Solution', _solution.text), ('University', _university.text), ('Processor', _processor.text),
      ('Technologies', _technologies.text), ('Estimated cost (ILS)', _cost.text)])
      if (pair.$2.trim().isNotEmpty) _section(pair.$1, pair.$2),
    const Divider(),
    for (final (label, valid) in [
      ('Short and full descriptions', _summary.text.trim().isNotEmpty && _description.text.trim().isNotEmpty),
      ('Hardware components (${_parts.length})', _parts.isNotEmpty),
      ('Cover image', _images.any((row) => row['isCover'] == true)),
    ]) ListTile(contentPadding: EdgeInsets.zero,
      leading: Icon(valid ? Icons.check_circle_outline : Icons.error_outline,
        color: valid ? EngiColors.accentDark : Theme.of(context).colorScheme.error), title: Text(label)),
    if (_parts.isNotEmpty) ...[
      const SizedBox(height: 12),
      for (final row in _parts) Text('${row['componentName']} × ${row['quantity']}'),
    ],
    if (_images.isNotEmpty) ...[
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final image in _images) SizedBox(width: 110, height: 80,
          child: ClipRRect(borderRadius: BorderRadius.circular(8),
            child: _PrivateProjectPhoto(repository: repo, path: image['url'] as String))),
      ]),
    ],
    const SizedBox(height: 12),
    Text('${_videos.length} videos · ${_resources.length} resources'),
    for (final item in [..._videos, ..._resources])
      Text((item['title'] ?? item['externalUrl'] ?? item['type']).toString(),
        maxLines: 2, overflow: TextOverflow.ellipsis),
    const SizedBox(height: 12),
    const EngiText('A moderator will verify the hardware nature of your project before publication.'),
  ]);

  bool _stepReady(int step) => switch (step) {
    0 => _title.text.trim().isNotEmpty &&
      widget.categories.any((category) => category.id == _category) &&
      _summary.text.trim().isNotEmpty,
    1 => _description.text.trim().isNotEmpty,
    2 => _parts.isNotEmpty,
    3 => _images.any((row) => row['isCover'] == true),
    _ => _validation(complete: true) == null,
  };

  Widget _navigationTile(int index) {
    final active = index == _step;
    final visited = index < _step;
    final complete = visited && _stepReady(index);
    final incomplete = visited && !complete;
    final scheme = Theme.of(context).colorScheme;
    final background = incomplete ? scheme.errorContainer
      : active || complete ? EngiColors.accentDark : scheme.surface;
    final foreground = incomplete ? scheme.onErrorContainer
      : active || complete ? Colors.white : scheme.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
        horizontalTitleGap: 10,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        selected: active,
        selectedTileColor: EngiColors.accent.withValues(alpha: .12),
        leading: Tooltip(
          message: '${steps[index]}: ${active ? 'Current step' : complete ? 'Complete' : incomplete ? 'Incomplete' : 'Upcoming'}',
          child: CircleAvatar(radius: 16, backgroundColor: background,
            foregroundColor: foreground,
            child: Icon(complete ? Icons.check : incomplete ? Icons.priority_high : icons[index], size: 17)),
        ),
        title: EngiText(steps[index], style: TextStyle(
          fontWeight: active ? FontWeight.w800 : FontWeight.w500)),
        onTap: !_busy && visited ? () => _goToStep(index) : null,
        ),
      ),
    );
  }

  Widget _navigation() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    for (var i = 0; i < steps.length; i++) _navigationTile(i),
    const Divider(),
    EngiText(_id == null ? 'Not saved yet' : '${hardwareProjectStatusLabel(_status ?? 'DRAFT')} · revision $_revision',
      style: Theme.of(context).textTheme.bodySmall),
  ]);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return PopScope(canPop: false,
      onPopInvokedWithResult: (didPop, _) { if (!didPop) _leave(); },
      child: Scaffold(
        appBar: AppBar(automaticallyImplyLeading: false,
          leading: widget.modal ? null : IconButton(tooltip: 'Back to projects', onPressed: _busy || _initializing ? null : _leave,
            icon: const Icon(Icons.arrow_back)),
          title: EngiText(widget.modal ? (widget.initial == null ? 'Publish a project' : 'Edit project') : 'Project workspace',
            style: widget.modal ? theme.textTheme.titleLarge?.copyWith(fontFamily: 'EngiSerif', fontWeight: FontWeight.w700, color: theme.colorScheme.primary) : null),
          actions: [if (widget.modal) IconButton(tooltip: 'Close project editor',
            onPressed: _busy || _initializing ? null : _leave, icon: const Icon(Icons.close)), const SizedBox(width: 8)]),
        bottomNavigationBar: _initializing || _loadFailed ? null : SafeArea(top: false,
          child: DecoratedBox(
            decoration: BoxDecoration(color: scheme.surface,
              border: Border(top: BorderSide(color: scheme.outlineVariant)),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .05),
                blurRadius: 12, offset: const Offset(0, -3))]),
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Center(heightFactor: 1, child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 8),
                    child: Text(_error!, maxLines: 3, overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: scheme.error))),
                  if (_uploadProgress != null) Padding(padding: const EdgeInsets.only(bottom: 6),
                    child: Text(_uploadProgress!, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(color: EngiColors.accentDark))),
                  if (_busy) const Padding(padding: EdgeInsets.only(bottom: 8), child: LinearProgressIndicator()),
                  Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10, runSpacing: 8, children: [
                    OutlinedButton.icon(onPressed: _busy ? null : () => _next(exit: true),
                      icon: const Icon(Icons.save_outlined, size: 18), label: EngiText(widget.modal ? 'Save as draft' : 'Save & exit')),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      if (_step > 0) TextButton.icon(onPressed: _busy ? null : () => _goToStep(_step - 1),
                        icon: const Icon(Icons.arrow_back, size: 18), label: const EngiText('Back')),
                      FilledButton.icon(onPressed: _busy ? null : _step == 4 ? _submit : () => _next(),
                        style: FilledButton.styleFrom(backgroundColor: EngiColors.accentDark, foregroundColor: Colors.white),
                        icon: Icon(_step == 4 ? Icons.send_outlined : Icons.arrow_forward),
                        label: EngiText(_step == 4 ? 'Submit for review' : 'Save & continue')),
                    ]),
                  ]),
                ]),
              )),
            ),
          )),
        body: _initializing ? const Center(child: CircularProgressIndicator()) :
          _loadFailed ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            EngiText(_error ?? 'Could not load draft'), TextButton(onPressed: _initialize, child: const EngiText('Retry')),
          ])) : EngiPageScroll(
          key: ValueKey(_step), maxWidth: 1100, padding: EdgeInsets.fromLTRB(
            EngiContent.insetFor(MediaQuery.sizeOf(context).width), 18,
            EngiContent.insetFor(MediaQuery.sizeOf(context).width), 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (!widget.modal) ...[
            EngiText('ENGINEERING COMMUNITY / PUBLISH', style: theme.textTheme.labelSmall?.copyWith(
              color: EngiColors.accentDark, fontWeight: FontWeight.w800, letterSpacing: 1.4)),
            const SizedBox(height: 8),
            EngiText(widget.initial == null ? 'Share your hardware project' : 'Edit your hardware project',
              style: theme.textTheme.headlineMedium?.copyWith(fontFamily: 'EngiSerif', fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            ],
            Row(children: [
              Expanded(child: Text('${context.tr('Step')} ${_step + 1} ${context.tr('of')} 5 · ${context.tr(steps[_step])}')),
              const SizedBox(width: 8),
              Text('${_step + 1} / ${steps.length}', textDirection: TextDirection.ltr, style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700, color: EngiColors.accentDark)),
            ]),
            const SizedBox(height: 10),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: (_previousStep + 1) / steps.length, end: (_step + 1) / steps.length),
              duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              builder: (_, value, _) => ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(
                value: value, minHeight: widget.modal ? 4 : 7, color: EngiColors.accentDark,
                backgroundColor: scheme.outlineVariant.withValues(alpha: .45))),
            ),
            SizedBox(height: widget.modal ? 12 : 18),
            LayoutBuilder(builder: (context, area) {
              final form = Card(elevation: widget.modal ? 0 : 3, shadowColor: scheme.shadow.withValues(alpha: .16),
                surfaceTintColor: Colors.transparent, margin: EdgeInsets.zero, color: scheme.surface,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: scheme.outlineVariant)),
                child: Padding(padding: EdgeInsets.all(widget.modal ? 16 : 20), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(width: widget.modal ? 36 : 46, height: widget.modal ? 36 : 46, decoration: BoxDecoration(
                      color: EngiColors.accent.withValues(alpha: .13), borderRadius: BorderRadius.circular(12)),
                      child: Icon(icons[_step], color: EngiColors.accentDark, size: 25)),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      EngiText(steps[_step], style: (widget.modal ? theme.textTheme.titleLarge : theme.textTheme.headlineSmall)?.copyWith(fontFamily: 'EngiSerif', fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6), EngiText(descriptions[_step]),
                    ])),
                  ]),
                  SizedBox(height: widget.modal ? 14 : 22),
                  TweenAnimationBuilder<double>(key: ValueKey(_step), tween: Tween(begin: 0.0, end: 1.0),
                    duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 250),
                    curve: Curves.easeOutCubic,
                    builder: (_, value, child) => Opacity(opacity: .72 + .28 * value,
                      child: Transform.translate(offset: Offset((_step >= _previousStep ? 12.0 : -12.0) * (1 - value), 0), child: child)),
                    child: switch (_step) { 0 => _basics(), 1 => _details(), 2 => _components(), 3 => _media(), _ => _review() }),
                ])));
              if (area.maxWidth < 730) return form;
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 240, child: Material(
                  color: scheme.surface.withValues(alpha: .72),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .65))),
                  clipBehavior: Clip.antiAlias,
                  child: Padding(padding: const EdgeInsets.all(10), child: _navigation()),
                )), const SizedBox(width: 22), Expanded(child: form),
              ]);
            }),
          ]),
        ),
      ));
  }
}

class _PrivateProjectPhoto extends StatefulWidget {
  const _PrivateProjectPhoto({required this.repository, required this.path});
  final HardwareProjectsRepository repository;
  final String path;
  @override
  State<_PrivateProjectPhoto> createState() => _PrivateProjectPhotoState();
}
class _PrivateProjectPhotoState extends State<_PrivateProjectPhoto> {
  late Future<Uint8List> _photo = widget.repository.privateImage(widget.path);
  @override
  void didUpdateWidget(covariant _PrivateProjectPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) _photo = widget.repository.privateImage(widget.path);
  }
  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(future: _photo, builder: (_, snapshot) {
    if (snapshot.hasData) return Image.memory(snapshot.data!, fit: BoxFit.cover);
    return Center(child: Icon(snapshot.hasError ? Icons.broken_image_outlined : Icons.image_outlined));
  });
}

class _ResourceDialog extends StatefulWidget {
  const _ResourceDialog({required this.youtube, required this.pdf});
  final bool youtube, pdf;
  @override
  State<_ResourceDialog> createState() => _ResourceDialogState();
}
class _ResourceDialogState extends State<_ResourceDialog> {
  final _title = TextEditingController(), _url = TextEditingController();
  String _type = 'PDF';
  String? _error;
  @override
  void dispose() { _title.dispose(); _url.dispose(); super.dispose(); }
  void _save() {
    final uri = Uri.tryParse(_url.text.trim());
    if ((!widget.youtube && _title.text.trim().isEmpty) ||
        (!widget.pdf && (uri == null || uri.scheme != 'https' || uri.host.isEmpty || uri.userInfo.isNotEmpty))) {
      setState(() => _error = 'Enter a title and valid HTTPS link where required.'); return;
    }
    Navigator.pop(context, <String, String>{
      if (!widget.youtube) ...{'title': _title.text.trim(), 'type': _type},
      if (!widget.pdf) 'url': _url.text.trim(),
    });
  }
  @override
  Widget build(BuildContext context) => AlertDialog(title: Text(widget.youtube ? 'YouTube video' : widget.pdf ? 'PDF resource' : 'External resource'),
    content: SizedBox(width: 450, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      if (!widget.youtube) ...[
        TextField(controller: _title, maxLength: 160, decoration: InputDecoration(labelText: context.tr('Resource title'))),
        DropdownButtonFormField<String>(initialValue: _type, isExpanded: true, decoration: InputDecoration(labelText: context.tr('Resource type')),
          items: [for (final type in ['PDF', 'CIRCUIT_DIAGRAM', 'PCB_DESIGN', if (!widget.pdf) ...['SOURCE_CODE', 'LINK']])
            DropdownMenuItem(value: type, child: Text(type.replaceAll('_', ' ')))],
          onChanged: (value) => setState(() => _type = value!)),
        const SizedBox(height: 12),
      ],
      if (!widget.pdf) TextField(controller: _url, maxLength: 2048, decoration: InputDecoration(labelText: context.tr('HTTPS URL'))),
      if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
    ]))),
    actions: [TextButton(onPressed: () => Navigator.pop(context), child: const EngiText('Cancel')),
      FilledButton(onPressed: _save, child: Text(widget.pdf ? 'Choose file' : 'Add link'))]);
}
