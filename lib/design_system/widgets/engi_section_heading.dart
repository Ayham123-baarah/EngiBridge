import '../../l10n/engi_localization.dart';
import 'package:flutter/material.dart';
import '../design_tokens.dart';

/// Shared section hierarchy with actions that reflow on narrow screens.
class EngiSectionHeading extends StatelessWidget {
  const EngiSectionHeading({super.key, required this.title,
    this.subtitle, this.actions = const []});
  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final heading = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      EngiText(title, style: theme.textTheme.headlineSmall?.copyWith(
        fontFamily: 'EngiSerif', fontFamilyFallback: const ['Georgia', 'serif'],
        fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.primary)),
      if (subtitle != null) ...[
        const SizedBox(height: 5),
        Text(subtitle!, style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant)),
      ],
    ]);
    final controls = Wrap(spacing: 4, runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center, children: actions);
    return LayoutBuilder(builder: (context, area) =>
      area.maxWidth >= 560 && MediaQuery.textScalerOf(context).scale(1) <= 1.3
        ? Row(children: [Expanded(child: heading), const SizedBox(width: 16), controls])
        : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            heading,
            if (actions.isNotEmpty) ...[const SizedBox(height: 6), controls],
          ]));
  }
}
