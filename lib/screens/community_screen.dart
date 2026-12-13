import '../l10n/engi_localization.dart';
import 'package:flutter/material.dart';

import '../design_system/design_tokens.dart';
import '../design_system/widgets/engi_page_scroll.dart';
import '../design_system/widgets/engi_section_heading.dart';

/// Member discovery is live. A social feed is not available yet.
class CommunityScreen extends StatelessWidget {
  const CommunityScreen({super.key, required this.onFindPeople, required this.onProjects});
  final VoidCallback onFindPeople, onProjects;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget action(IconData icon, String title, String description,
      String button, VoidCallback onTap) => Card(
        margin: EdgeInsets.zero, elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EngiRadius.lg),
          side: BorderSide(color: theme.dividerColor)),
        child: Padding(padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(width: 48, height: 48,
              decoration: BoxDecoration(color: EngiColors.accent.withValues(alpha: .14),
                borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: theme.colorScheme.secondary, size: 26)),
            const SizedBox(height: 16),
            EngiText(title, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            EngiText(description, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 20),
            OutlinedButton.icon(onPressed: onTap, icon: const Icon(Icons.arrow_forward, size: 18),
              label: EngiText(button)),
          ])),
      );
    return LayoutBuilder(builder: (context, viewport) => EngiPageScroll(
      maxWidth: EngiContent.maxWidth,
      padding: EdgeInsets.all(EngiContent.insetFor(viewport.maxWidth)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const EngiSectionHeading(title: 'Community',
          subtitle: 'Connect with engineers, discover their work, and build together.'),
        const SizedBox(height: 24),
        Container(width: double.infinity, padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(color: theme.brightness == Brightness.dark ? EngiColors.darkRaised : EngiColors.primary,
            borderRadius: BorderRadius.circular(EngiRadius.lg)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const EngiText('ENGINEERING NETWORK', style: TextStyle(
              color: EngiColors.darkMuted, fontWeight: FontWeight.w700, letterSpacing: 1.6)),
            const SizedBox(height: 12),
            EngiText('Great ideas grow together.', style: theme.textTheme.headlineSmall?.copyWith(
              color: EngiColors.canvas, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            const EngiText('Find members by name or username, explore their profiles and connect through messages.',
              style: TextStyle(color: EngiColors.canvas)),
          ])),
        const SizedBox(height: 24),
        EngiText('Explore the network', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        LayoutBuilder(builder: (context, area) {
          final cards = [
            action(Icons.groups_outlined, 'Members', 'Discover members and visit their public profiles.',
              'Browse members', onFindPeople),
            action(Icons.account_tree_outlined, 'Engineering projects', 'Discover published work and the teams behind it.',
              'Explore projects', onProjects),
          ];
          return area.maxWidth >= 680
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: cards[0]), const SizedBox(width: 16), Expanded(child: cards[1])])
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                cards[0], const SizedBox(height: 12), cards[1]]);
        }),
        const SizedBox(height: 24),
        Row(children: [
          Icon(Icons.info_outline, size: 18, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(child: EngiText('Community posts and discussions are not available yet.',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant))),
        ]),
      ]),
    ));
  }
}
