import 'package:flutter/material.dart';

/// Neutral static placeholders for list and account statistics loading.
class EngiSkeletonRows extends StatelessWidget {
  const EngiSkeletonRows({super.key, this.stats = false});
  final bool stats;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.outlineVariant.withValues(alpha: .24);
    Widget bar(double width, double height) => Container(width: width, height: height,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)));
    return Semantics(label: 'Loading', child: ExcludeSemantics(
      child: LayoutBuilder(builder: (context, area) {
        final columns = stats ? (area.maxWidth >= 650 ? 4 : 2) : 1;
        final width = (area.maxWidth - (columns - 1) * 12) / columns;
        return Wrap(spacing: 12, runSpacing: 12, children: [
          for (var i = 0; i < (stats ? 4 : 3); i++)
            SizedBox(width: width, child: Card(child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                bar(30, 22), const SizedBox(height: 12),
                bar(stats ? 45 : 180, 20), const SizedBox(height: 10),
                bar(stats ? 76 : 120, 12),
              ]),
            ))),
        ]);
      }),
    ));
  }
}
