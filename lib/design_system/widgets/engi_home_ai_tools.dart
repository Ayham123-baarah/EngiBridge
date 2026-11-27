import 'package:flutter/material.dart';

import '../../screens/ai_tools_screen.dart';
import '../design_tokens.dart';

/// Preview links to existing AI tool screens, not implemented AI services.
class EngiHomeAiTools extends StatelessWidget {
  const EngiHomeAiTools({super.key, required this.onOpen});

  final ValueChanged<AiToolsView> onOpen;

  static const _tools = [
    (AiToolsView.advisor, Icons.lightbulb_outline, 'AI Project Advisor',
      'Explore project ideas.'),
    (AiToolsView.planner, Icons.assignment_outlined, 'Project Planner',
      'Plan tasks and components.'),
    (AiToolsView.compatibility, Icons.electrical_services, 'Compatibility Checker',
      'Explore hardware compatibility.'),
    (AiToolsView.identifier, Icons.camera_alt_outlined, 'Component Identifier',
      'Explore image-based identification.'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          children: [
            Text('AI Engineering Tools',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontFamily: 'EngiSerif',
                fontFamilyFallback: const ['Georgia', 'serif'],
                fontWeight: FontWeight.w700)),
            TextButton(
              onPressed: () => onOpen(AiToolsView.list),
              child: const Text('Explore tools')),
          ],
        ),
        const SizedBox(height: 8),
        Material(
          color: EngiColors.primary,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Preview · Under development',
                  style: TextStyle(color: EngiColors.canvas, fontSize: 13)),
                const SizedBox(height: 14),
                LayoutBuilder(builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 920 ? 4
                      : constraints.maxWidth >= 520 ? 2 : 1;
                  final width = (constraints.maxWidth - (columns - 1) * 12)
                      / columns;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final tool in _tools)
                        SizedBox(
                          width: width,
                          child: Material(
                            color: Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                              side: BorderSide(
                                color: EngiColors.canvas.withValues(alpha: .32))),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => onOpen(tool.$1),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(tool.$2, color: EngiColors.accent, size: 28),
                                    const SizedBox(height: 12),
                                    Text(tool.$3, style: const TextStyle(
                                      color: EngiColors.canvas,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15)),
                                    const SizedBox(height: 6),
                                    Text(tool.$4, style: const TextStyle(
                                      color: EngiColors.canvas, fontSize: 13)),
                                    const SizedBox(height: 8),
                                    const Align(
                                      alignment: Alignment.centerRight,
                                      child: Icon(Icons.arrow_forward,
                                        color: EngiColors.accent, size: 19)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                }),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
