import 'package:flutter/material.dart';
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
      fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback));
  }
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
        Stack(clipBehavior: Clip.none, children: [
          Container(height: stats == null ? 126 : 156, width: double.infinity,
            decoration: const BoxDecoration(gradient: LinearGradient(colors: [EngiColors.primary, EngiColors.accentDark])),
            child: profile?.coverUrl == null ? null : Image.network(profile!.coverUrl!, fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox.shrink())),
          Positioned(left: 20, bottom: -30, child: Container(
            decoration: BoxDecoration(shape: BoxShape.circle, color: theme.colorScheme.surface),
            padding: const EdgeInsets.all(4), child: ProfileAvatar(name: name, url: profile?.avatarUrl, radius: 42))),
        ]),
        Padding(padding: const EdgeInsets.fromLTRB(20, 44, 20, 20),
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
