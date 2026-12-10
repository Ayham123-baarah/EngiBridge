import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/profile_identity_repository.dart';
import '../../models/profile_identity.dart';
import '../design_tokens.dart';
import 'engi_hover.dart';

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.name, this.url, this.radius = 32});
  final String name;
  final String? url;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final words = name.trim().split(RegExp(r'\s+')).where((x) => x.isNotEmpty);
    final initials = words.isEmpty ? 'EB' : words.take(2).map((x) => String.fromCharCode(x.runes.first)).join().toUpperCase();
    final fallback = CircleAvatar(radius: radius, backgroundColor: EngiColors.accent,
      foregroundColor: EngiColors.accentInk, child: Text(initials, style: TextStyle(fontSize: radius * .67, fontWeight: FontWeight.w700)));
    if (url == null) return fallback;
    return ClipOval(child: Image.network(url!, width: radius * 2, height: radius * 2,
      fit: BoxFit.cover, frameBuilder: (context, child, frame, loaded) =>
        loaded || frame != null ? child : fallback, errorBuilder: (_, _, _) => fallback));
  }
}

/// For views that only receive a user ID, resolve the photo once per mount.
class MemberProfileAvatar extends StatefulWidget {
  const MemberProfileAvatar({super.key, required this.name, this.userId, this.radius = 24});
  final String name;
  final String? userId;
  final double radius;
  @override
  State<MemberProfileAvatar> createState() => _MemberProfileAvatarState();
}

class _MemberProfileAvatarState extends State<MemberProfileAvatar> {
  Future<ProfileIdentity?>? _profile;
  @override
  void initState() { super.initState(); _load(); }
  @override
  void didUpdateWidget(covariant MemberProfileAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId) _load();
  }
  void _load() {
    final id = widget.userId;
    _profile = id == null ? null : _read(id);
  }
  Future<ProfileIdentity?> _read(String id) async {
    try { return await const ProfileIdentityRepository().view(id); } catch (_) { return null; }
  }
  @override
  Widget build(BuildContext context) => FutureBuilder<ProfileIdentity?>(
    key: ValueKey(widget.userId), future: _profile,
    builder: (context, snapshot) => ProfileAvatar(name: widget.name,
      url: snapshot.data?.avatarUrl, radius: widget.radius));
}

Future<void> showProfilePhoto(BuildContext context, String url, String title) async {
  await showDialog<void>(context: context, barrierColor: Colors.black87,
    builder: (context) => Dialog(
      backgroundColor: const Color(0xFF171717),
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1100),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(padding: const EdgeInsets.fromLTRB(20, 8, 8, 8), child: Row(children: [
            Expanded(child: Text(title, style: const TextStyle(color: Colors.white, fontSize: 17))),
            IconButton(tooltip: 'Close photo', color: Colors.white,
              onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
          ])),
          Flexible(child: SizedBox(width: double.infinity,
            height: MediaQuery.sizeOf(context).height * .72,
            child: InteractiveViewer(minScale: 1, maxScale: 4, child: Center(
              child: Image.network(url, fit: BoxFit.contain,
                loadingBuilder: (context, child, progress) => progress == null ? child :
                  const Center(child: CircularProgressIndicator(color: Colors.white)),
                errorBuilder: (_, _, _) => const Text('Photo unavailable', style: TextStyle(color: Colors.white))),
            )))),
          const Padding(padding: EdgeInsets.all(12), child: Text('Scroll or pinch to zoom · Drag to pan',
            style: TextStyle(color: Colors.white70, fontSize: 12))),
        ])),
    ));
}

class ProfileIdentityHeader extends StatelessWidget {
  const ProfileIdentityHeader({super.key, required this.name, this.identity, this.subtitle, this.actions = const [], this.portfolioStats});
  final String name;
  final ProfileIdentity? identity;
  final String? subtitle;
  final List<Widget> actions;
  /// Optional public-portfolio summary; the private profile keeps its layout.
  final Widget? portfolioStats;
  @override
  Widget build(BuildContext context) {
    final profile = identity;
    final theme = Theme.of(context);
    final stats = portfolioStats;
    final identityInfo = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(name, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700,
        fontFamily: stats == null ? null : 'EngiSerif',
        color: stats == null ? null : EngiColors.primary)),
      if (profile != null && profile.username.isNotEmpty)
        Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(child: Text('@${profile.username}', overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(color: EngiColors.accentDark))),
          IconButton(tooltip: 'Copy username', visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.copy_outlined, size: 17), onPressed: () async {
              await Clipboard.setData(ClipboardData(text: '@${profile.username}'));
              if (context.mounted) ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                const SnackBar(content: Text('Username copied')));
            }),
        ]),
      if (subtitle != null) Text(subtitle!),
      if (profile != null) ...[
        if (profile.major.isNotEmpty || profile.university.isNotEmpty)
          Text([profile.major, profile.university].where((x) => x.isNotEmpty).join(' · ')),
        if (profile.createdAt != null) Text('Member since ${MaterialLocalizations.of(context).formatMonthYear(profile.createdAt!.toLocal())}',
          style: theme.textTheme.bodySmall),
        if (profile.bio.isNotEmpty) ...[const SizedBox(height: 12), Text(profile.bio)],
        if (profile.skills.isNotEmpty) ...[const SizedBox(height: 12),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final skill in profile.skills)
            Chip(label: Text(skill), backgroundColor: stats == null ? null : EngiColors.accent.withValues(alpha: .09))])],
      ],
    ]);
    final actionRow = Wrap(spacing: 8, runSpacing: 8, children: stats == null ? actions : [
      for (final action in actions) EngiHover(scale: 1.035, scrollAware: true, child: action),
    ]);
    return Card(elevation: 0, margin: EdgeInsets.zero, clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EngiRadius.lg),
        side: BorderSide(color: theme.dividerColor)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        LayoutBuilder(builder: (context, area) {
          final coverHeight = (area.maxWidth * .25).clamp(180.0, 300.0).toDouble();
          final cover = profile?.coverUrl;
          final avatar = profile?.avatarUrl;
          return SizedBox(height: coverHeight + 38, child: Stack(children: [
            Positioned(left: 0, right: 0, top: 0, height: coverHeight,
              child: Material(
                child: Ink(decoration: const BoxDecoration(gradient: LinearGradient(
                  colors: [EngiColors.primary, EngiColors.accentDark])),
                  child: cover == null ? const SizedBox.expand() :
                    Stack(fit: StackFit.expand, children: [
                      Image.network(cover, fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox.shrink()),
                      Material(color: Colors.transparent, child: InkWell(
                        mouseCursor: SystemMouseCursors.zoomIn,
                        onTap: () => showProfilePhoto(context, cover, 'Cover photo'),
                        child: const Align(alignment: Alignment.topRight,
                          child: Padding(padding: EdgeInsets.all(12),
                            child: CircleAvatar(backgroundColor: Colors.black54, radius: 17,
                              child: Icon(Icons.fullscreen, color: Colors.white, size: 20)))))),
                    ]),
                ),
              )),
            Positioned(left: 20, bottom: 0, child: Material(
              color: theme.colorScheme.surface, shape: const CircleBorder(),
              child: Padding(padding: const EdgeInsets.all(4),
                child: Semantics(button: avatar != null, label: 'Open profile photo',
                  child: Tooltip(message: avatar == null ? name : 'View profile photo',
                    child: InkWell(customBorder: const CircleBorder(),
                      mouseCursor: avatar == null ? SystemMouseCursors.basic : SystemMouseCursors.zoomIn,
                      onTap: avatar == null ? null : () => showProfilePhoto(context, avatar, 'Profile photo'),
                      child: ProfileAvatar(name: name, url: avatar, radius: area.maxWidth < 450 ? 42 : 52))))),
            )),
          ]));
        }),
        Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: LayoutBuilder(builder: (context, area) {
            if (stats == null) {
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                identityInfo,
                if (actions.isNotEmpty) ...[const SizedBox(height: 14), actionRow],
              ]);
            }
            final side = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              stats,
              if (actions.isNotEmpty) ...[const SizedBox(height: 16), actionRow],
            ]);
            if (area.maxWidth >= 720 && MediaQuery.textScalerOf(context).scale(14) <= 20) {
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 3, child: identityInfo),
                const SizedBox(width: 28),
                Expanded(flex: 2, child: side),
              ]);
            }
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              identityInfo, const SizedBox(height: 18), side,
            ]);
          })),
      ]),
    );
  }
}
