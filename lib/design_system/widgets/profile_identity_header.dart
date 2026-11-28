import 'package:flutter/material.dart';
import '../../models/profile_identity.dart';
import '../design_tokens.dart';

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
      fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback));
  }
}

class ProfileIdentityHeader extends StatelessWidget {
  const ProfileIdentityHeader({super.key, required this.name, this.identity, this.subtitle, this.actions = const []});
  final String name;
  final ProfileIdentity? identity;
  final String? subtitle;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) {
    final profile = identity;
    final theme = Theme.of(context);
    return Card(elevation: 0, margin: EdgeInsets.zero, clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EngiRadius.lg),
        side: BorderSide(color: theme.dividerColor)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Stack(clipBehavior: Clip.none, children: [
          Container(height: 126, width: double.infinity,
            decoration: const BoxDecoration(gradient: LinearGradient(colors: [EngiColors.primary, EngiColors.accentDark])),
            child: profile?.coverUrl == null ? null : Image.network(profile!.coverUrl!, fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox.shrink())),
          Positioned(left: 20, bottom: -30, child: Container(
            decoration: BoxDecoration(shape: BoxShape.circle, color: theme.colorScheme.surface),
            padding: const EdgeInsets.all(4), child: ProfileAvatar(name: name, url: profile?.avatarUrl, radius: 42))),
        ]),
        Padding(padding: const EdgeInsets.fromLTRB(20, 44, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
            if (subtitle != null) Text(subtitle!),
            if (profile != null) ...[
              if (profile.major.isNotEmpty || profile.university.isNotEmpty)
                Text([profile.major, profile.university].where((x) => x.isNotEmpty).join(' · ')),
              if (profile.createdAt != null) Text('Member since ${MaterialLocalizations.of(context).formatMonthYear(profile.createdAt!.toLocal())}',
                style: theme.textTheme.bodySmall),
              if (profile.bio.isNotEmpty) ...[const SizedBox(height: 12), Text(profile.bio)],
              if (profile.skills.isNotEmpty) ...[const SizedBox(height: 12),
                Wrap(spacing: 6, runSpacing: 6, children: [for (final skill in profile.skills) Chip(label: Text(skill))])],
            ],
            if (actions.isNotEmpty) ...[const SizedBox(height: 14), Wrap(spacing: 8, runSpacing: 8, children: actions)],
          ])),
      ]),
    );
  }
}
