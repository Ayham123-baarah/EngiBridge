import 'package:flutter/material.dart';
import '../design_tokens.dart';

/// Shared editorial title and action layout for the two browse workspaces.
class EngiBrowseHeading extends StatelessWidget {
  const EngiBrowseHeading({super.key, required this.eyebrow, required this.title,
    required this.subtitle, required this.actions, this.inlineAt = 680});
  final String eyebrow, title, subtitle;
  final Widget actions;
  final double inlineAt;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, area) {
    final theme = Theme.of(context);
    final heading = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(eyebrow, style: theme.textTheme.labelSmall?.copyWith(
        color: EngiColors.accentDark, letterSpacing: 1.6, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      Text(title, style: theme.textTheme.headlineMedium?.copyWith(
        fontFamily: 'EngiSerif', fontSize: area.maxWidth >= 680 ? 38 : 28,
        letterSpacing: -.7, fontWeight: FontWeight.w700, color: EngiColors.primary)),
      const SizedBox(height: 5),
      Text(subtitle, style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant)),
    ]);
    return SizedBox(width: double.infinity, child: area.maxWidth >= inlineAt
      ? Row(children: [Expanded(child: heading), const SizedBox(width: 24), actions])
      : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        heading, const SizedBox(height: 14), actions,
      ]));
  });
}

/// The count is optional: projects do not currently expose category totals.
/// Content determines the height so two-line labels never get clipped.
class EngiBrowseCategoryTile extends StatelessWidget {
  const EngiBrowseCategoryTile({super.key, required this.label, required this.icon,
    required this.selected, required this.onTap, this.count});
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = selected ? EngiColors.accentDark : scheme.onSurfaceVariant;
    return Padding(padding: const EdgeInsets.only(bottom: 2),
      child: Semantics(selected: selected, button: true, child: Material(
        type: MaterialType.transparency,
        child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(EngiRadius.md),
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 160),
            constraints: const BoxConstraints(minHeight: 36),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: selected ? EngiColors.accent.withValues(alpha: .14) : Colors.transparent,
              borderRadius: BorderRadius.circular(EngiRadius.md),
              border: Border.all(color: selected ? EngiColors.accentDark : Colors.transparent)),
            child: Row(children: [
              Icon(icon, size: 19, color: color),
              const SizedBox(width: 8),
              Expanded(child: Text(label, style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 13, height: 1.2, color: selected ? EngiColors.accentDark : scheme.onSurface,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500))),
              if (count != null) ...[
                const SizedBox(width: 5),
                Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  constraints: const BoxConstraints(minWidth: 23),
                  decoration: BoxDecoration(color: color.withValues(alpha: .10),
                    borderRadius: BorderRadius.circular(20)),
                  child: Text('$count', textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall?.copyWith(color: color))),
              ],
            ]),
          ),
        ),
      )),
    );
  }
}
