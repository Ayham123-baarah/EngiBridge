import 'package:flutter/material.dart';

import '../../screens/ai_tools_screen.dart';
import '../design_tokens.dart';

/// Preview links to existing AI tool screens, not implemented AI services.
class EngiHomeAiTools extends StatelessWidget {
  const EngiHomeAiTools({super.key, required this.onOpen});

  final ValueChanged<AiToolsView> onOpen;

  static const _tools = [
    (AiToolsView.advisor, Icons.lightbulb_outline, 'AI Project Advisor'),
    (AiToolsView.planner, Icons.assignment_outlined, 'Project Planner'),
    (AiToolsView.compatibility, Icons.electrical_services, 'Compatibility Checker'),
    (AiToolsView.identifier, Icons.camera_alt_outlined, 'Component Identifier'),
  ];

  Widget _intro() => ColoredBox(
    color: EngiColors.primary,
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Center(
            child: SizedBox(
              width: 116,
              height: 96,
              child: ExcludeSemantics(
                child: CustomPaint(painter: _CircuitPainter()),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Your engineering toolkit.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'EngiSerif',
              fontFamilyFallback: ['Georgia', 'serif'],
              color: EngiColors.canvas,
              fontSize: 22,
              fontWeight: FontWeight.w700,
              height: 1.3,
            )),
          const SizedBox(height: 10),
          const Text('Under development',
            textAlign: TextAlign.center,
            style: TextStyle(color: EngiColors.canvas, fontSize: 13)),
        ],
      ),
    ),
  );

  Widget _links(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var index = 0; index < _tools.length; index++) ...[
            if (index > 0)
              Divider(height: 1, color: theme.colorScheme.outlineVariant),
            InkWell(
              onTap: () => onOpen(_tools[index].$1),
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 18),
                child: Row(
                  children: [
                    Icon(_tools[index].$2, color: EngiColors.accentDark, size: 25),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(_tools[index].$3,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600)),
                    ),
                    const SizedBox(width: 8),
                    Icon(Icons.chevron_right,
                      color: theme.colorScheme.primary, size: 21),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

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
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: LayoutBuilder(builder: (context, constraints) {
            if (constraints.maxWidth < 620) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [_intro(), _links(context)],
              );
            }
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(flex: 1, child: _intro()),
                  Expanded(flex: 2, child: _links(context)),
                ],
              ),
            );
          }),
        ),
      ],
    );
  }
}

class _CircuitPainter extends CustomPainter {
  const _CircuitPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 116, size.height / 96);
    final line = Paint()
      ..color = EngiColors.canvas
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    canvas.drawRRect(RRect.fromRectAndRadius(
      const Rect.fromLTWH(34, 24, 48, 48), const Radius.circular(4)), line);
    canvas.drawRRect(RRect.fromRectAndRadius(
      const Rect.fromLTWH(41, 31, 34, 34), const Radius.circular(2)), line);
    for (var i = 0; i < 4; i++) {
      final x = 40.0 + i * 12;
      final y = 30.0 + i * 12;
      final top = 8.0 + (i % 2) * 5;
      final bottom = 88.0 - (i % 2) * 5;
      final left = 8.0 + (i % 2) * 6;
      final right = 108.0 - (i % 2) * 6;
      canvas.drawLine(Offset(x, 24), Offset(x, top), line);
      canvas.drawLine(Offset(x, 72), Offset(x, bottom), line);
      canvas.drawLine(Offset(34, y), Offset(left, y), line);
      canvas.drawLine(Offset(82, y), Offset(right, y), line);
      for (final point in [
        Offset(x, top), Offset(x, bottom),
        Offset(left, y), Offset(right, y),
      ]) {
        canvas.drawCircle(point, 2, line);
      }
    }
    final text = TextPainter(
      text: const TextSpan(text: 'AI', style: TextStyle(
        color: EngiColors.accent, fontSize: 19, fontWeight: FontWeight.w700)),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, Offset(58 - text.width / 2, 48 - text.height / 2));
    text.dispose();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CircuitPainter oldDelegate) => false;
}
