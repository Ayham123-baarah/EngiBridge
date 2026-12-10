import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import '../design_system/widgets/engi_notice.dart';
import '../models/profile_identity.dart';
import '../services/profile_identity_repository.dart';
import '../services/auth_session.dart';
import '../design_system/widgets/engi_page_scroll.dart';
import '../design_system/widgets/profile_identity_header.dart';

class ProfileIdentityEditor extends StatefulWidget {
  const ProfileIdentityEditor({super.key, required this.profile, required this.onChanged,
    required this.onEditName, required this.onBack});
  final ProfileIdentity profile;
  final ValueChanged<ProfileIdentity> onChanged;
  final Future<void> Function() onEditName;
  final VoidCallback onBack;
  @override
  State<ProfileIdentityEditor> createState() => _ProfileIdentityEditorState();
}
class _ProfileIdentityEditorState extends State<ProfileIdentityEditor> {
  final _form = GlobalKey<FormState>();
  final _repository = const ProfileIdentityRepository();
  late ProfileIdentity _profile = widget.profile;
  late final _bio = TextEditingController(text: _profile.bio);
  late final _university = TextEditingController(text: _profile.university);
  late final _major = TextEditingController(text: _profile.major);
  late final _skills = TextEditingController(text: _profile.skills.join(', '));
  late final _username = TextEditingController(text: _profile.username);
  late final _github = TextEditingController(text: _profile.githubUsername);
  bool _busy = false;
  String? _error;
  String? _photoError;
  bool _photoBusy = false;

  @override
  void dispose() {
    for (final c in [_bio, _university, _major, _skills, _github, _username]) { c.dispose(); }
    super.dispose();
  }

  Future<void> _run(Future<ProfileIdentity?> Function() operation, {bool photo = false}) async {
    if (_busy) return;
    setState(() { _busy = true; _photoBusy = photo; if (photo) { _photoError = null; } else { _error = null; } });
    try {
      final updated = await operation();
      if (!mounted || updated == null) return;
      setState(() => _profile = updated);
      widget.onChanged(updated);
      EngiNotice.show(context, 'Profile updated.', kind: EngiNoticeKind.success);
    } on AuthApiException catch (e) {
      if (mounted) setState(() { if (photo) { _photoError = e.message; } else { _error = e.message; } });
    } catch (_) {
      if (mounted) setState(() { if (photo) { _photoError = 'Could not update photo. Try again.'; } else { _error = 'Could not update your profile. Try again.'; } });
    } finally {
      if (mounted) setState(() { _busy = false; _photoBusy = false; });
    }
  }

  Future<void> _pick(String kind) => _run(() async {
    final file = await openFile(acceptedTypeGroups: const [
      XTypeGroup(label: 'Images', extensions: ['jpg', 'jpeg', 'jfif', 'png', 'webp', 'gif', 'tif', 'tiff', 'avif', 'heic', 'heif'], mimeTypes: ['image/*'])]);
    if (file == null) return null;
    if (await file.length() > 25 * 1024 * 1024) throw const AuthApiException('Choose an image up to 25 MiB.');
    return _repository.upload(kind, await file.readAsBytes());
  }, photo: true);

  Future<void> _remove(String kind) async {
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: Text('Remove $kind photo?'), content: const Text('This photo will no longer appear on your profile.'),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Remove'))],
    ));
    if (mounted && confirmed == true) await _run(() => _repository.remove(kind), photo: true);
  }

  Widget _field(TextEditingController controller, String label, int max, {int lines = 1,
    String? Function(String?)? validator}) => Padding(padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(controller: controller, enabled: !_busy, maxLength: max, maxLines: lines,
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()), validator: validator));

  @override
  Widget build(BuildContext context) => EngiPageScroll(maxWidth: 900, showBackToTop: true, child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: _busy ? null : widget.onBack,
        icon: const Icon(Icons.arrow_back), label: const Text('Back to overview'))),
      ProfileIdentityHeader(name: _profile.name, identity: _profile),
      const SizedBox(height: 16),
      Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Profile photos', style: Theme.of(context).textTheme.titleLarge),
        const Text('Photos are visible to others, including anyone with the image link. High-resolution images are resized automatically. Up to 25 MiB and 80 MP. JPG, PNG, WebP, GIF, TIFF and AVIF; HEIC depends on decoder support.'),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(onPressed: _busy ? null : () => _pick('avatar'), icon: const Icon(Icons.photo_camera_outlined), label: const Text('Change avatar')),
          if (_profile.avatarUrl != null) TextButton(onPressed: _busy ? null : () => _remove('avatar'), child: const Text('Remove avatar')),
          OutlinedButton.icon(onPressed: _busy ? null : () => _pick('cover'), icon: const Icon(Icons.image_outlined), label: const Text('Change cover')),
          if (_profile.coverUrl != null) TextButton(onPressed: _busy ? null : () => _remove('cover'), child: const Text('Remove cover')),
        ]),
        if (_photoBusy) ...[const SizedBox(height: 12), const LinearProgressIndicator(), const Text('Processing photo...')],
        if (_photoError != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_photoError!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
      ]))),
      const SizedBox(height: 12),
      Card(child: Padding(padding: const EdgeInsets.all(20), child: Form(key: _form, child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Engineering identity', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          const Text('These optional details are visible to signed-in EngiBridge members.'),
          Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: _busy ? null : () => _run(() async {
            await widget.onEditName();
            return _repository.mine();
          }), child: const Text('Edit display name'))),
          _field(_username, 'EngiBridge username (without @)', 40, validator: (v) =>
            RegExp(r'^[A-Za-z0-9][A-Za-z0-9._]{2,39}
          _field(_university, 'University', 120),
          _field(_major, 'Major', 120),
          _field(_skills, 'Skills (comma separated)', 500, lines: 2, validator: (value) {
            final items = (value ?? '').split(',').map((x) => x.trim()).where((x) => x.isNotEmpty).toList();
            return items.length > 12 || items.any((x) => x.runes.length > 40) ? 'Up to 12 skills, 40 characters each' : null;
          }),
          _field(_github, 'GitHub username', 39, validator: (v) =>
            RegExp(r'^(?:[A-Za-z0-9]+(?:-[A-Za-z0-9]+)*)?$').hasMatch(v?.trim() ?? '') ? null : 'Enter a GitHub username, not a URL'),
          if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          FilledButton(onPressed: _busy ? null : () {
            if (_form.currentState!.validate()) {
              _run(() => _repository.save({'bio': _bio.text.trim(), 'university': _university.text.trim(),
                'major': _major.text.trim(), 'skills': _skills.text.split(',').map((x) => x.trim()).where((x) => x.isNotEmpty).toList(),
                'githubUsername': _github.text.trim(), 'username': _username.text.trim().toLowerCase()}));
            }
          }, child: Text(_busy ? 'Saving...' : 'Save profile')),
        ],
      )))),
    ],
  ));
}
).hasMatch(v?.trim() ?? '')
              ? null : '3–40 letters, numbers, dots or underscores'),
          _field(_bio, 'Bio', 500, lines: 4),
          _field(_university, 'University', 120),
          _field(_major, 'Major', 120),
          _field(_skills, 'Skills (comma separated)', 500, lines: 2, validator: (value) {
            final items = (value ?? '').split(',').map((x) => x.trim()).where((x) => x.isNotEmpty).toList();
            return items.length > 12 || items.any((x) => x.runes.length > 40) ? 'Up to 12 skills, 40 characters each' : null;
          }),
          _field(_github, 'GitHub username', 39, validator: (v) =>
            RegExp(r'^(?:[A-Za-z0-9]+(?:-[A-Za-z0-9]+)*)?$').hasMatch(v?.trim() ?? '') ? null : 'Enter a GitHub username, not a URL'),
          if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          FilledButton(onPressed: _busy ? null : () {
            if (_form.currentState!.validate()) {
              _run(() => _repository.save({'bio': _bio.text.trim(), 'university': _university.text.trim(),
                'major': _major.text.trim(), 'skills': _skills.text.split(',').map((x) => x.trim()).where((x) => x.isNotEmpty).toList(),
                'githubUsername': _github.text.trim()}));
            }
          }, child: Text(_busy ? 'Saving...' : 'Save profile')),
        ],
      )))),
    ],
  ));
}
