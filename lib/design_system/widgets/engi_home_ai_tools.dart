import 'package:flutter/material.dart';

import '../../screens/ai_tools_screen.dart';
import '../design_tokens.dart';
import 'engi_hover.dart';
import 'engi_reveal.dart';

/// Navigation to the existing AI tool screens, independent of AI services.
class EngiHomeAiTools extends StatelessWidget {
  const EngiHomeAiTools({super.key, required this.onOpen});
  final ValueChanged<AiToolsView> onOpen;

  static const _tools = [
    (AiToolsView.advisor, Icons.lightbulb_outline, 'AI Project Advisor',
      'Find your next engineering idea.', 'Discover ideas',
      Color(0xFF125B58), Color(0xFF217A75)),
    (AiToolsView.planner, Icons.assignment_outlined, 'Project Planner',
      'From concept to a structured project roadmap.', 'Plan your project',
      EngiColors.primary, Color(0xFF81442E)),
    (AiToolsView.compatibility, Icons.electrical_services, 'Compatibility Checker',
      'Explore how electronic components work together.', 'Check compatibility',
      Color(0xFF304B52), Color(0xFF47666B)),
    (AiToolsView.identifier, Icons.camera_alt_outlined, 'Component Identifier',
      'Explore image-based component identification.', 'Identify a component',
      Color(0xFF584632), Color(0xFF796347)),
  ];

  Widget _tool(int index) {
    final tool = _tools[index];
    return EngiReveal(
      duration: Duration(milliseconds: 320 + index * 85),
      child: _AiToolCard(
        index: index, icon: tool.$2, title: tool.$3, description: tool.$4,
        action: tool.$5, start: tool.$6, end: tool.$7,
        onOpen: () => onOpen(tool.$1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, children: [
          Text('AI Engineering Tools', style: theme.textTheme.headlineSmall?.copyWith(
            fontFamily: 'EngiSerif', fontFamilyFallback: const ['Georgia', 'serif'],
            fontWeight: FontWeight.w700, color: theme.colorScheme.primary)),
          EngiHover(child: TextButton.icon(onPressed: () => onOpen(AiToolsView.list),
            label: const Text('Explore tools'), icon: const Icon(Icons.arrow_forward, size: 18),
            iconAlignment: IconAlignment.end)),
        ]),
      const SizedBox(height: 4),
      Text('Intelligent tools for every stage of your engineering journey.',
        style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
      const SizedBox(height: 16),
      LayoutBuilder(builder: (context, area) {
        if (area.maxWidth < 620) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < _tools.length; i++) ...[
              if (i > 0) const SizedBox(height: 16),
              _tool(i),
            ],
          ]);
        }
        return Column(children: [
          for (var i = 0; i < _tools.length; i += 2) ...[
            if (i > 0) const SizedBox(height: 16),
            IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: _tool(i)), const SizedBox(width: 16), Expanded(child: _tool(i + 1)),
            ])),
          ],
        ]);
      }),
    ]);
  }
}

class _AiToolCard extends StatefulWidget {
  const _AiToolCard({required this.index, required this.icon, required this.title,
    required this.description, required this.action, required this.start,
    required this.end, required this.onOpen});
  final int index;
  final IconData icon;
  final String title;
  final String description;
  final String action;
  final Color start;
  final Color end;
  final VoidCallback onOpen;

  @override
  State<_AiToolCard> createState() => _AiToolCardState();
}

class _AiToolCardState extends State<_AiToolCard> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reduced = MediaQuery.disableAnimationsOf(context);
    final active = (_hovered || _focused) && !reduced;
    final duration = reduced ? Duration.zero : const Duration(milliseconds: 180);
    final titleStyle = theme.textTheme.titleLarge?.copyWith(
      color: Colors.white, fontWeight: FontWeight.w700);
    final bodyStyle = theme.textTheme.bodyMedium?.copyWith(
      color: EngiColors.surface, height: 1.4);
    double lineHeight(TextStyle? style, double fallback) =>
      MediaQuery.textScalerOf(context).scale(style?.fontSize ?? fallback) * (style?.height ?? 1.35);
    final radius = BorderRadius.circular(EngiRadius.lg);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedSlide(offset: active ? const Offset(0, -.018) : Offset.zero,
        duration: duration, curve: Curves.easeOut,
        child: AnimatedScale(
          scale: reduced ? 1 : _pressed ? .985 : active ? 1.015 : 1,
          duration: duration, curve: Curves.easeOut,
          child: AnimatedContainer(duration: duration,
            decoration: BoxDecoration(borderRadius: radius,
              boxShadow: active ? [
                BoxShadow(color: widget.start.withValues(alpha: .27),
                  blurRadius: 19, offset: const Offset(0, 6)),
              ] : const []),
            child: Material(color: widget.start, borderRadius: radius, clipBehavior: Clip.antiAlias,
              child: Ink(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                    colors: [widget.start, widget.end]),
                  border: Border.all(color: Colors.white.withValues(alpha: .16))),
                child: InkWell(
                  onTap: widget.onOpen,
                  onFocusChange: (value) => setState(() => _focused = value),
                  onHighlightChanged: (value) => setState(() => _pressed = value),
                  mouseCursor: SystemMouseCursors.click,
                  hoverColor: Colors.white.withValues(alpha: .035),
                  focusColor: Colors.white.withValues(alpha: .10),
                  child: Padding(padding: const EdgeInsets.all(20),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min, children: [
                        Row(children: [
                          AnimatedSlide(offset: active ? const Offset(0, -.065) : Offset.zero,
                            duration: duration, curve: Curves.easeOut,
                            child: AnimatedScale(scale: active ? 1.07 : 1,
                              duration: duration, curve: Curves.easeOut,
                              child: Container(width: 48, height: 48,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: .12),
                                  border: Border.all(color: Colors.white.withValues(alpha: .17)),
                                  borderRadius: BorderRadius.circular(12)),
                                child: Icon(widget.icon, color: EngiColors.surface, size: 26)))),
                          const Spacer(),
                          ExcludeSemantics(child: SizedBox(width: 120, height: 58,
                            child: CustomPaint(painter: _EngineeringArtwork(widget.index)))),
                        ]),
                        const SizedBox(height: 14),
                        Text(widget.title, style: titleStyle),
                        const SizedBox(height: 7),
                        ConstrainedBox(constraints: BoxConstraints(minHeight: 2 * lineHeight(bodyStyle, 14)),
                          child: Text(widget.description, style: bodyStyle)),
                        const SizedBox(height: 8),
                        Divider(height: 16, color: Colors.white.withValues(alpha: .22)),
                        const SizedBox(height: 5),
                        Row(children: [
                          Expanded(child: Text(widget.action, style: theme.textTheme.labelLarge?.copyWith(
                            color: EngiColors.surface, fontWeight: FontWeight.w700))),
                          AnimatedSlide(offset: active ? const Offset(.15, -.15) : Offset.zero,
                            duration: duration, curve: Curves.easeOut,
                            child: const Icon(Icons.arrow_outward, color: EngiColors.surface, size: 20)),
                        ]),
                      ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Small original engineering diagrams, drawn locally without image assets.
class _EngineeringArtwork extends CustomPainter {
  const _EngineeringArtwork(this.index);
  final int index;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 120, size.height / 58);
    final line = Paint()..color = EngiColors.surface.withValues(alpha: .48)
      ..strokeWidth = 1.25..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round;
    final faint = Paint()..color = EngiColors.surface.withValues(alpha: .13)
      ..strokeWidth = .7..style = PaintingStyle.stroke;
    final dot = Paint()..color = EngiColors.surface.withValues(alpha: .65);
    for (var x = 8.0; x < 120; x += 12) {
      canvas.drawLine(Offset(x, 3), Offset(x, 55), faint);
    }
    for (var y = 6.0; y < 58; y += 12) {
      canvas.drawLine(Offset(3, y), Offset(117, y), faint);
    }
    void route(List<Offset> points) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final point in points.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(path, line);
    }
    void node(double x, double y) => canvas.drawCircle(Offset(x, y), 2.3, dot);
    void rect(double x, double y, double w, double h) => canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), const Radius.circular(3)), line);

    switch (index) {
      case 0:
        // Idea network with a central chip.
        rect(47, 16, 26, 26);
        rect(54, 23, 12, 12);
        for (final y in [21.0, 29.0, 37.0]) {
          route([Offset(47, y), Offset(35, y), Offset(27, y - 8), Offset(10, y - 8)]);
          route([Offset(73, y), Offset(85, y), Offset(93, y + 8), Offset(110, y + 8)]);
          node(10, y - 8);
          node(110, y + 8);
        }
        break;
      case 1:
        // Three connected roadmap stages.
        for (var i = 0; i < 3; i++) {
          final x = 8.0 + 40 * i;
          rect(x, 14, 24, 30);
          route([Offset(x + 6, 24), Offset(x + 10, 28), Offset(x + 18, 20)]);
          route([Offset(x + 6, 35), Offset(x + 18, 35)]);
          if (i < 2) {
            route([Offset(x + 24, 29), Offset(x + 40, 29)]);
            node(x + 32, 29);
          }
        }
        break;
      case 2:
        // Two circuit modules connected through signal lines.
        rect(9, 15, 31, 28);
        rect(80, 15, 31, 28);
        rect(16, 22, 17, 14);
        rect(87, 22, 17, 14);
        for (final y in [21.0, 29.0, 37.0]) {
          route([Offset(40, y), Offset(51, y), Offset(57, y + 4), Offset(65, y + 4),
            Offset(71, y), Offset(80, y)]);
          node(40, y);
          node(80, y);
        }
        break;
      default:
        // Scan frame around an integrated circuit.
        for (final x in [30.0, 90.0]) {
          final direction = x == 30 ? 1.0 : -1.0;
          route([Offset(x + 12 * direction, 6), Offset(x, 6), Offset(x, 18)]);
          route([Offset(x, 40), Offset(x, 52), Offset(x + 12 * direction, 52)]);
        }
        rect(46, 16, 28, 26);
        rect(54, 23, 12, 12);
        for (final y in [21.0, 29.0, 37.0]) {
          route([Offset(39, y), Offset(46, y)]);
          route([Offset(74, y), Offset(81, y)]);
        }
        route(const [Offset(18, 29), Offset(102, 29)]);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_EngineeringArtwork oldDelegate) => index != oldDelegate.index;
}
