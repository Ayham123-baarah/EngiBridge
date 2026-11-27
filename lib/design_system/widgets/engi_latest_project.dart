import 'package:flutter/material.dart';

import '../design_tokens.dart';

/// Home section reserved for the latest published engineering project.
/// No project data is fabricated while the Projects module is unfinished.
class EngiLatestProject extends StatelessWidget {
  const EngiLatestProject({super.key, required this.onBrowse});

  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Latest project',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontFamily: 'EngiSerif',
            fontFamilyFallback: const ['Georgia', 'serif'],
            fontWeight: FontWeight.w700,
          )),
        const SizedBox(height: 12),
        Card(
          clipBehavior: Clip.antiAlias,
          child: LayoutBuilder(builder: (context, constraints) {
            final wide = constraints.maxWidth >= 560;
            final illustration = ColoredBox(
              color: EngiColors.primary,
              child: SizedBox(
                height: wide ? 176 : 120,
                child: Center(
                  child: Icon(Icons.folder_open_outlined,
                    color: EngiColors.canvas, size: 56),
                ),
              ),
            );
            final content = Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Engineering projects',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700, color: scheme.primary)),
                  const SizedBox(height: 8),
                  Text('Project sharing is under development. The latest '
                    'published project will appear here when it is available.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant)),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: onBrowse,
                    icon: const Icon(Icons.arrow_forward, size: 18),
                    label: const Text('Browse projects'),
                  ),
                ],
              ),
            );
            return wide
                ? Row(children: [
                    Expanded(flex: 1, child: illustration),
                    Expanded(flex: 2, child: content),
                  ])
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [illustration, content],
                  );
          }),
        ),
      ],
    );
  }
}
