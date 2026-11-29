import 'package:flutter/material.dart';

import '../../screens/ai_tools_screen.dart';
import '../design_tokens.dart';
import 'engi_hover.dart';

/// Four real navigation targets; AI services themselves remain previews.
class EngiHomeAiTools extends StatelessWidget {
  const EngiHomeAiTools({super.key, required this.onOpen});

  final ValueChanged<AiToolsView> onOpen;

  static const _tools = [
    (AiToolsView.advisor, Icons.lightbulb_outline, 'AI Project Advisor',
      'Discover ideas that match your engineering interests.', EngiColors.accentDark),
    (AiToolsView.planner, Icons.assignment_outlined, 'Project Planner',
      'Turn an idea into a structured project roadmap.', EngiColors.primary),
    (AiToolsView.compatibility, Icons.electrical_services, 'Compatibility Checker',
      'Explore how electronic components work together.', Color(0xFF354F55)),
    (AiToolsView.identifier, Icons.camera_alt_outlined, 'Component Identifier',
      'Explore image-based component identification.', Color(0xFF65513E)),
  ];

  Widget _tool(BuildContext context, int index) {
    final tool = _tools[index];
    final theme = Theme.of(context);
    return EngiHover(scale: 1.018, lift: .012, shadow: true,
      child: Material(color: tool.$5, borderRadius: BorderRadius.circular(EngiRadius.lg),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: () => onOpen(tool.$1),
          mouseCursor: SystemMouseCursors.click,
          child: Stack(children: [
            Positioned(right: -18, top: -18, child: IgnorePointer(child: Icon(
              tool.$2, size: 142, color: Colors.white.withValues(alpha: .045)))),
            Padding(padding: const EdgeInsets.all(20), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min,
              children: [
                Row(children: [
                  Container(width: 46, height: 46, decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(12)),
                    child: Icon(tool.$2, color: EngiColors.surface, size: 25)),
                  const Spacer(),
                  const Icon(Icons.arrow_outward, color: EngiColors.surface, size: 19),
                ]),
                const SizedBox(height: 14),
                Text(tool.$3, style: theme.textTheme.titleLarge?.copyWith(
                  color: Colors.white, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(tool.$4, style: theme.textTheme.bodyMedium?.copyWith(
                  color: EngiColors.surface, height: 1.4)),
                const SizedBox(height: 14),
                const Text('Explore preview', style: TextStyle(
                  color: EngiColors.surface, fontWeight: FontWeight.w600)),
              ],
            )),
          ]),
        ),
      ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, children: [
          Text('AI Engineering Tools', style: theme.textTheme.headlineSmall?.copyWith(
            fontFamily: 'EngiSerif', fontFamilyFallback: const ['Georgia', 'serif'],
            fontWeight: FontWeight.w700, color: EngiColors.primary)),
          EngiHover(child: TextButton(onPressed: () => onOpen(AiToolsView.list),
            child: const Text('Explore tools'))),
        ]),
      const SizedBox(height: 4),
      Text('Your engineering toolkit.', style: theme.textTheme.bodyMedium),
      const SizedBox(height: 4),
      Text('Under development — explore the tool previews.',
        style: theme.textTheme.bodySmall?.copyWith(color: EngiColors.muted)),
      const SizedBox(height: 16),
      LayoutBuilder(builder: (context, area) {
        if (area.maxWidth < 620) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < _tools.length; i++) ...[
              if (i > 0) const SizedBox(height: 14),
              _tool(context, i),
            ],
          ]);
        }
        return Column(children: [
          for (var i = 0; i < _tools.length; i += 2) ...[
            if (i > 0) const SizedBox(height: 16),
            IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: _tool(context, i)),
              const SizedBox(width: 16),
              Expanded(child: _tool(context, i + 1)),
            ])),
          ],
        ]);
      }),
    ]);
  }
}
