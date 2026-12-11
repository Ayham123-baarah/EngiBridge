import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../design_system/design_tokens.dart';
import '../design_system/widgets/engi_details_layout.dart';
import '../design_system/widgets/project_part_picker.dart';
import '../design_system/widgets/project_video_player.dart';
import '../services/auth_session.dart';
import '../services/hardware_projects_repository.dart';
import '../utils/marketplace_search.dart';

String? projectPublicMediaUrl(String id, Object? value, String kind) {
  if (value is! String || !const ['images', 'videos', 'resources'].contains(kind)) return null;
  final segments = value.split('/');
  final uuid = RegExp(r'^[a-f0-9-]{36}$');
  if (segments.length != 5 || segments[0].isNotEmpty || segments[1] != 'projects' ||
      segments[2] != id || segments[3] != kind ||
      !uuid.hasMatch(id) || !uuid.hasMatch(segments[4])) {
    return null;
  }
  return Uri.parse(const String.fromEnvironment('API_BASE_URL',
    defaultValue: 'http://localhost:3000')).resolve(value).toString();
}

/// Only embed the canonical YouTube links accepted by the backend.
String? projectYouTubeEmbedUrl(Object? value) {
  if (value is! String) return null;
  final uri = Uri.tryParse(value);
  if (uri == null || uri.scheme != 'https' || uri.host != 'www.youtube.com' ||
      uri.userInfo.isNotEmpty || uri.hasPort || uri.path != '/watch') {
    return null;
  }
  final id = uri.queryParameters['v'];
  if (id == null || !RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(id)) return null;
  return 'https://www.youtube-nocookie.com/embed/$id';
}

String? projectPartProductId(Map<String, dynamic> row) {
  final catalogId = row['catalogComponentId'];
  final listingId = row['marketplaceListingId'];
  if (catalogId != null && listingId == null) return catalogId.toString();
  if (listingId is String && listingId.isNotEmpty && catalogId == null) return 'listing:$listingId';
  return null;
}

/// Rank real products by their stored identity first, then by name.
List<Map<String, dynamic>> projectPartMatches(Map<String, dynamic> part,
    List<Map<String, dynamic>> products, {String? query}) {
  final linkedId = projectPartProductId(part);
  final search = query ?? (part['componentName'] ?? '').toString();
  final matches = <(Map<String, dynamic>, int)>[];
  final seen = <String>{};
  for (final product in products) {
    final id = projectPartProductId(product);
    if (id == null || !seen.add(id)) continue;
    final score = id == linkedId ? -1
      : marketplaceNameScore((product['componentName'] ?? '').toString(), search);
    if (score != null) matches.add((product, score));
  }
  matches.sort((a, b) {
    final rank = a.$2.compareTo(b.$2);
    if (rank != 0) return rank;
    return (a.$1['componentName'] ?? '').toString().compareTo(
      (b.$1['componentName'] ?? '').toString());
  });
  return matches.take(5).map((match) => match.$1).toList();
}

class ProjectOverviewSections extends StatefulWidget {
  const ProjectOverviewSections({super.key, required this.repository,
    required this.projectId, required this.mine, required this.section, this.fallback, this.onOpenProduct});
  final HardwareProjectsRepository repository;
  final String projectId;
  final bool mine;
  final String section;
  final Widget? fallback;
  final void Function(String id, String name)? onOpenProduct;

  @override
  State<ProjectOverviewSections> createState() => _ProjectOverviewSectionsState();
}

class _ProjectOverviewSectionsState extends State<ProjectOverviewSections> {
  late Future<Map<String, dynamic>> _data = _load();
  bool _busy = false;

  Future<Map<String, dynamic>> _load() async {
    final id = widget.projectId;
    final repo = widget.repository;
    if (widget.section == 'components') {
      final parts = widget.mine ? await repo.ownerComponents(id)
        : projectRows((await repo.publicRequest('/projects/${Uri.encodeComponent(id)}/components'))['items']);
      if (parts.any((p) => projectPartKey(p) != null)) {
        try {
          final options = await repo.availableParts();
          final photos = {for (final p in options) projectPartKey(p): p['imageUrl']};
          return {'items': [for (final p in parts) {...p, 'imageUrl': photos[projectPartKey(p)]}]};
        } catch (_) {
          // A catalog outage must not hide the documented parts.
        }
      }
      return {'items': parts};
    }
    final suffix = widget.mine ? '/private-${widget.section}' : '/${widget.section}';
    return widget.mine ? repo.privateContent(id, suffix)
      : repo.publicRequest('/projects/${Uri.encodeComponent(id)}$suffix');
  }

  Widget _panel(String title, IconData icon, Widget child) {
    return EngiDetailsPanel(padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(width: 38, height: 38, decoration: BoxDecoration(
            color: EngiColors.accent.withValues(alpha: .12), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: EngiColors.accentDark, size: 21)), const SizedBox(width: 10),
          Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontFamily: 'EngiSerif', fontWeight: FontWeight.w700, color: EngiColors.primary))),
        ]),
        const SizedBox(height: 14), child,
      ]));
  }

  Future<void> _openFile(Map<String, dynamic> row, {required bool video}) async {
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
      } else if (widget.mine) {
        final kind = video ? 'private-videos' : 'private-resources';
        final bytes = await authSession.privateProjectFile('/projects/${widget.projectId}/$kind/${row['id']}');
        if (!mounted) return;
        final name = video ? 'project-video.mp4' : 'project-resource.pdf';
        final file = XFile.fromData(bytes, name: name, mimeType: video ? 'video/mp4' : 'application/pdf');
        if (kIsWeb) {
          await file.saveTo(name);
        } else {
          final location = await getSaveLocation(suggestedName: name);
          if (location != null && mounted) await file.saveTo(location.path);
        }
      } else {
        final url = projectPublicMediaUrl(widget.projectId, row['url'], video ? 'videos' : 'resources');
        if (url == null || !await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)) {
          throw const AuthApiException('Could not open project file.');
        }
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _findParts(List<Map<String, dynamic>> rows) async {
    final open = widget.onOpenProduct;
    if (open == null) return;
    final selection = await showDialog<(String, String)>(context: context,
      builder: (_) => _ProjectPartsFinder(repository: widget.repository, parts: rows));
    if (!mounted || selection == null) return;
    open(selection.$1, selection.$2);
  }

  Widget _parts(List<Map<String, dynamic>> rows) => _panel('Hardware components', Icons.memory,
    Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('${rows.length} component types · ${rows.fold<int>(0, (sum, row) => sum + (row['quantity'] as int))} units'),
      const SizedBox(height: 12),
      if (rows.isEmpty) const Text('No components documented.'),
      for (final row in rows) Padding(padding: const EdgeInsets.only(bottom: 10),
        child: _PartHoverSurface(child: Row(children: [
          ProjectPartPhoto(url: row['imageUrl'] as String?, size: 60),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${row['componentName']}', style: const TextStyle(fontWeight: FontWeight.w700)),
            Text(projectPartSource(row), style: const TextStyle(color: EngiColors.accentDark, fontSize: 12)),
            if ((row['notes'] ?? '').toString().isNotEmpty) Text('${row['notes']}'),
          ])),
          const SizedBox(width: 8),
          Chip(label: Text('×${row['quantity']}')),
        ]))),
      if (rows.isNotEmpty && widget.onOpenProduct != null) ...[
        const Divider(),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: () => _findParts(rows),
          style: FilledButton.styleFrom(
            backgroundColor: EngiColors.accentDark,
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 42),
          ),
          icon: const Icon(Icons.storefront_outlined),
          label: const Text('Find components in Marketplace'),
        ),
      ],
    ]));

  String? _videoPlayerUrl(Map<String, dynamic> row) {
    if (!kIsWeb) return null;
    if (row['type'] == 'YOUTUBE') return projectYouTubeEmbedUrl(row['externalUrl']);
    if (row['type'] == 'VIDEO' && !widget.mine) {
      return projectPublicMediaUrl(widget.projectId, row['url'], 'videos');
    }
    return null;
  }

  Future<void> _watchVideo(Map<String, dynamic> row) async {
    final url = _videoPlayerUrl(row);
    if (url == null) {
      await _openFile(row, video: true);
      return;
    }
    final youtube = row['type'] == 'YOUTUBE';
    await showDialog<void>(context: context, builder: (dialogContext) => Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 900),
        child: SingleChildScrollView(padding: const EdgeInsets.all(18), child: Column(
          mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(youtube ? 'YouTube demo' : 'Project demo',
                style: Theme.of(dialogContext).textTheme.titleLarge?.copyWith(
                  fontFamily: 'EngiSerif', fontWeight: FontWeight.w700))),
              IconButton(tooltip: 'Close video', onPressed: () => Navigator.pop(dialogContext),
                icon: const Icon(Icons.close)),
            ]),
            const SizedBox(height: 12),
            AspectRatio(aspectRatio: 16 / 9, child: ColoredBox(color: Colors.black,
              child: ProjectVideoPlayer(url: url, youtube: youtube))),
            const SizedBox(height: 8),
            Align(alignment: Alignment.centerRight, child: TextButton.icon(
              onPressed: () => _openFile(row, video: true),
              icon: const Icon(Icons.open_in_new),
              label: Text(youtube ? 'Watch on YouTube' : 'Open in browser'),
            )),
          ],
        )),
      ),
    ));
  }

  Widget _videoTile(Map<String, dynamic> row, int index, int count) {
    final inline = _videoPlayerUrl(row) != null;
    final youtube = row['type'] == 'YOUTUBE';
    final label = youtube ? 'YouTube video' : 'MP4 video';
    final title = row['title']?.toString().trim() ?? '';
    final scheme = Theme.of(context).colorScheme;
    return Padding(padding: const EdgeInsets.only(bottom: 8), child: Material(
      color: scheme.surfaceContainerHighest.withValues(alpha: .35),
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(hoverColor: EngiColors.accent.withValues(alpha: .10),
        onTap: _busy ? null : () => _watchVideo(row), child: Padding(
        padding: const EdgeInsets.all(12), child: Row(children: [
          Container(width: 72, height: 48,
            decoration: BoxDecoration(color: EngiColors.primary, borderRadius: BorderRadius.circular(8)),
            child: const Icon(Icons.play_circle_outline, color: Colors.white, size: 30)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title.isNotEmpty ? title : (count == 1 ? 'Project demo' : 'Project demo ${index + 1}'),
              style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(inline ? '$label · Watch video' : label, style: Theme.of(context).textTheme.bodySmall),
          ])),
          Icon(inline ? Icons.play_arrow_rounded : (widget.mine && !youtube ? Icons.download : Icons.open_in_new),
            color: EngiColors.accentDark),
        ]),
      )),
    ));
  }

  Widget _resources(Map<String, dynamic> data) {
    final videos = projectRows(data['videos']);
    final resources = projectRows(data['resources']);
    Widget tile(Map<String, dynamic> row, bool video) => Material(
      type: MaterialType.transparency,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
      hoverColor: EngiColors.accent.withValues(alpha: .10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10),
      leading: Icon(video ? Icons.play_circle_outline : Icons.description_outlined, color: EngiColors.accentDark),
      title: Text('${row['title'] ?? (row['type'] == 'YOUTUBE' ? 'YouTube video' : 'Project demo')}'),
      subtitle: Text(row['type'] == 'VIDEO' ? 'MP4 video' : '${row['type']}'),
      trailing: Icon(row['externalUrl'] != null || (video && !widget.mine) ? Icons.open_in_new : Icons.download),
      onTap: _busy ? null : () => _openFile(row, video: video)));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _panel('Demo videos', Icons.play_circle_outline, Column(children: [
        if (_busy) const LinearProgressIndicator(),
        if (videos.isEmpty) const Text('No demo videos uploaded.'),
        for (var i = 0; i < videos.length; i++) _videoTile(videos[i], i, videos.length),
      ])),
      const SizedBox(height: 18),
      _panel('Reports & resources', Icons.folder_open, Column(children: [
        if (resources.isEmpty) const Text('No supporting resources uploaded.'),
        for (final row in resources) tile(row, false),
      ])),
    ]);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(future: _data,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return widget.fallback ?? const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator());
      }
      if (snapshot.hasError || !snapshot.hasData) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (widget.fallback != null) widget.fallback!,
          TextButton.icon(onPressed: () => setState(() { _data = _load(); }),
            icon: const Icon(Icons.refresh), label: Text('Retry loading ${widget.section}')),
        ]);
      }
      final data = snapshot.data!;
      if (widget.section == 'images') {
        final rows = projectRows(data['items']);
        final ordered = [...rows.where((r) => r['isCover'] == true), ...rows.where((r) => r['isCover'] != true)];
        if (ordered.isEmpty) return widget.fallback ?? const Text('No images.');
        return _ProjectGallery(repository: widget.repository, id: widget.projectId, mine: widget.mine, rows: ordered);
      }
      return widget.section == 'components' ? _parts(projectRows(data['items'])) : _resources(data);
    });
}

class _ProjectPartsFinder extends StatefulWidget {
  const _ProjectPartsFinder({required this.repository, required this.parts});
  final HardwareProjectsRepository repository;
  final List<Map<String, dynamic>> parts;

  @override
  State<_ProjectPartsFinder> createState() => _ProjectPartsFinderState();
}

class _ProjectPartsFinderState extends State<_ProjectPartsFinder> {
  late Future<List<Map<String, dynamic>>> _products = widget.repository.availableParts();
  int _selected = 0;
  late final TextEditingController _search = TextEditingController(
    text: (widget.parts.first['componentName'] ?? '').toString());

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _select(int index) => setState(() {
    _selected = index;
    _search.text = (widget.parts[index]['componentName'] ?? '').toString();
  });

  @override
  Widget build(BuildContext context) {
    final part = widget.parts[_selected];
    final linkedId = projectPartProductId(part);
    return Dialog(
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760, maxHeight: 680),
        child: SizedBox(width: 760, child: SingleChildScrollView(
          padding: const EdgeInsets.all(22), child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text('Find project components',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontFamily: 'EngiSerif', fontWeight: FontWeight.w700))),
              IconButton(tooltip: 'Close', onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close)),
            ]),
            const SizedBox(height: 6),
            const Text('Explore catalog products and available student listings. Check specifications and stock before buying.'),
            const SizedBox(height: 16),
            FutureBuilder<List<Map<String, dynamic>>>(future: _products,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Padding(padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()));
                }
                if (snapshot.hasError || !snapshot.hasData) {
                  return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Text('Could not load marketplace products.'),
                    TextButton(onPressed: () => setState(() { _products = widget.repository.availableParts(); }),
                      child: const Text('Retry')),
                  ]));
                }
                final matches = projectPartMatches(part, snapshot.data!, query: _search.text);
                final hasLinked = linkedId != null && matches.any((p) => projectPartProductId(p) == linkedId);
                return Column(mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Text('Choose a project component', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (var i = 0; i < widget.parts.length; i++)
                      ChoiceChip(label: Text('${widget.parts[i]['componentName']} ×${widget.parts[i]['quantity']}'),
                        selected: i == _selected, onSelected: (_) => _select(i)),
                  ]),
                  const SizedBox(height: 18),
                  TextField(controller: _search, onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(labelText: 'Search similar products',
                      prefixIcon: Icon(Icons.search))),
                  const SizedBox(height: 16),
                  Row(children: [
                    Expanded(child: Text('Search results (${matches.length})',
                      style: const TextStyle(fontWeight: FontWeight.w700))),
                  ]),
                  if (!hasLinked) ...[
                    const SizedBox(height: 6),
                    Text('No linked product available. Name matches are not verified replacements.',
                      style: Theme.of(context).textTheme.bodySmall),
                  ],
                  const SizedBox(height: 10),
                  if (matches.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 18),
                    child: Text('No matching products found. Try a shorter or more general search.')),
                  for (final product in matches)
                    Padding(padding: const EdgeInsets.only(bottom: 8),
                      child: Card(margin: EdgeInsets.zero, child: ListTile(
                        leading: ProjectPartPhoto(url: product['imageUrl'] as String?, size: 48),
                        title: Text('${product['componentName']}'),
                        subtitle: Text('${projectPartSource(product)} · ${projectPartProductId(product) == linkedId ? 'Linked product' : 'Similar name — verify compatibility'}'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.pop(context, (projectPartProductId(product)!, product['componentName'].toString())),
                      ))),
                ]);
              }),
          ],
        ))),
      ),
    );
  }
}

class _ProjectGallery extends StatefulWidget {
  const _ProjectGallery({required this.repository, required this.id, required this.mine, required this.rows});
  final HardwareProjectsRepository repository;
  final String id;
  final bool mine;
  final List<Map<String, dynamic>> rows;
  @override
  State<_ProjectGallery> createState() => _ProjectGalleryState();
}

class _ProjectGalleryState extends State<_ProjectGallery> {
  int _index = 0;
  final _private = <String, Future<Uint8List>>{};
  Widget _photo(int index, BoxFit fit) {
    final row = widget.rows[index];
    const error = Center(child: Icon(Icons.broken_image_outlined));
    if (widget.mine) {
      final path = '/projects/${widget.id}/private-images/${row['id']}';
      return FutureBuilder<Uint8List>(future: _private.putIfAbsent(path, () => widget.repository.privateImage(path)),
        builder: (_, snapshot) {
          if (snapshot.hasData) return Image.memory(snapshot.data!, fit: fit);
          return snapshot.hasError ? error : const Center(child: CircularProgressIndicator());
        });
    }
    final url = projectPublicMediaUrl(widget.id, row['url'], 'images');
    return url == null ? error : Image.network(url, fit: fit, errorBuilder: (_, _, _) => error);
  }

  Widget _galleryButton(String tooltip, IconData icon, VoidCallback onTap) => Material(
    color: Colors.white.withValues(alpha: .95),
    shape: const CircleBorder(side: BorderSide(color: Colors.black12)),
    child: IconButton(tooltip: tooltip, onPressed: onTap, icon: Icon(icon, size: 21),
      color: EngiColors.primary),
  );

  Future<void> _expand() async {
    var index = _index;
    await showDialog<void>(context: context, builder: (context) => Dialog.fullscreen(
      child: StatefulBuilder(builder: (context, update) => Scaffold(
        appBar: AppBar(title: Text('Photo ${index + 1} of ${widget.rows.length}')),
        body: Column(children: [
          Expanded(child: SizedBox.expand(child: InteractiveViewer(key: ValueKey(index), maxScale: 5,
            child: _photo(index, BoxFit.contain)))),
          SafeArea(top: false, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton(tooltip: 'Previous photo', onPressed: index == 0 ? null : () => update(() => index--),
              icon: const Icon(Icons.chevron_left)),
            Text('${index + 1} / ${widget.rows.length}'),
            IconButton(tooltip: 'Next photo', onPressed: index == widget.rows.length - 1 ? null : () => update(() => index++),
              icon: const Icon(Icons.chevron_right)),
          ])),
        ]),
      )),
    ));
    if (mounted) setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    ClipRRect(borderRadius: BorderRadius.circular(EngiRadius.md),
      child: AspectRatio(aspectRatio: 16 / 9,
      child: Stack(fit: StackFit.expand, children: [
        Material(color: Colors.white,
          child: InkWell(onTap: _expand, child: Padding(padding: const EdgeInsets.all(6),
            child: AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 160),
              child: SizedBox.expand(key: ValueKey(_index), child: _photo(_index, BoxFit.contain)),
            )))),
        Positioned(top: 10, right: 10, child: _galleryButton('Enlarge project photo', Icons.fullscreen, _expand)),
        if (_index > 0) Positioned(left: 8, top: 0, bottom: 0, child: Center(child: _galleryButton(
          'Previous image', Icons.chevron_left, () => setState(() => _index--)))),
        if (_index < widget.rows.length - 1) Positioned(right: 8, top: 0, bottom: 0, child: Center(child: _galleryButton(
          'Next image', Icons.chevron_right, () => setState(() => _index++)))),
      ]))),
    const SizedBox(height: 10),
    Row(children: [
      const Icon(Icons.photo_library_outlined, size: 16, color: EngiColors.accentDark),
      const SizedBox(width: 6),
      Text('${_index + 1} / ${widget.rows.length} photos',
        style: Theme.of(context).textTheme.bodySmall),
      const Spacer(),
      if (widget.rows[_index]['isCover'] == true) Text('Cover image',
        style: Theme.of(context).textTheme.bodySmall),
    ]),
    const SizedBox(height: 8),
    Wrap(spacing: 8, runSpacing: 8, children: [
      for (var i = 0; i < widget.rows.length; i++) Semantics(
        label: 'Project photo ${i + 1}', selected: i == _index, button: true,
        child: SizedBox(width: 88, height: 60, child: Stack(fit: StackFit.expand, children: [
          AnimatedContainer(duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero : const Duration(milliseconds: 160),
            curve: Curves.easeOut, padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(9),
              border: Border.all(color: i == _index ? EngiColors.accentDark : Theme.of(context).colorScheme.outlineVariant,
                width: i == _index ? 2 : 1)),
            child: ClipRRect(borderRadius: BorderRadius.circular(5), child: _photo(i, BoxFit.cover))),
          Material(type: MaterialType.transparency, borderRadius: BorderRadius.circular(9),
            clipBehavior: Clip.antiAlias,
            child: InkWell(borderRadius: BorderRadius.circular(9),
              mouseCursor: SystemMouseCursors.click,
              hoverColor: EngiColors.accent.withValues(alpha: .20),
              onTap: () => setState(() => _index = i))),
        ]))),
    ]),
  ]);
}

 
/// Documented parts are read-only here; hover highlights the row without
/// implying that clicking it purchases or opens a product.
class _PartHoverSurface extends StatefulWidget {
  const _PartHoverSurface({required this.child});
  final Widget child;

  @override
  State<_PartHoverSurface> createState() => _PartHoverSurfaceState();
}

class _PartHoverSurfaceState extends State<_PartHoverSurface> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _hovered = true),
    onExit: (_) => setState(() => _hovered = false),
    child: AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero : const Duration(milliseconds: 140),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: _hovered ? EngiColors.accent.withValues(alpha: .10)
          : Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: .22),
        borderRadius: BorderRadius.circular(12),
      ),
      child: widget.child,
    ),
  );
}
