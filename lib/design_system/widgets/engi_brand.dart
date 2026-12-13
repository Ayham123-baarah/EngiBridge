import 'package:flutter/material.dart';

import '../design_tokens.dart';

/// Original line-drawn bridge and a compact EB monogram.
/// Both variants are rendered in Flutter, without an image or font dependency.
class EngiBrand extends StatelessWidget {
  const EngiBrand({
    super.key,
    this.onBrown = false,
    this.compact = false,
    this.vertical = false,
    this.markOnly = false,
    this.showMonogram = true,
    this.markSize,
  });

  final bool onBrown;
  final bool compact;
  final bool vertical;
  final bool markOnly;
  final bool showMonogram;
  final double? markSize;

  @override
  Widget build(BuildContext context) {
    final foreground = onBrown ? EngiColors.canvas : Theme.of(context).colorScheme.primary;
    final background = onBrown ? (Theme.of(context).brightness == Brightness.dark ? EngiColors.darkSurface : EngiColors.primary) : Theme.of(context).colorScheme.surface;
    if (vertical) {
      return Semantics(
        label: 'EngiBridge',
        excludeSemantics: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: compact ? 48 : 64,
              height: compact ? 48 : 64,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: foreground.withValues(alpha: .35)),
              ),
              child: CustomPaint(painter: _BridgePainter(foreground)),
            ),
            SizedBox(height: compact ? 6 : 10),
            Text('EngiBridge', style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              color: foreground, fontWeight: FontWeight.w700,
            )),
          ],
        ),
      );
    }
    return Semantics(
      label: 'EngiBridge',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: markSize ?? (compact ? 34 : 48),
            height: markSize ?? (compact ? 34 : 48),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(EngiRadius.sm),
              border: Border.all(color: foreground.withValues(alpha: 0.45)),
            ),
            padding: const EdgeInsets.all(5),
            child: compact && showMonogram
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Expanded(
                        child: CustomPaint(
                          painter: _BridgePainter(foreground),
                          child: const SizedBox.expand(),
                        ),
                      ),
                      Text('EB', style: TextStyle(
                        color: foreground,
                        fontSize: 11,
                        height: 1,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      )),
                    ],
                  )
                : CustomPaint(painter: _BridgePainter(foreground)),
          ),
          if (!markOnly) SizedBox(width: compact ? 8 : 10),
          if (!markOnly) Flexible(
            child: Text(
              'EngiBridge',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: foreground,
                fontFamily: 'EngiSerif',
                fontFamilyFallback: const ['Georgia', 'Times New Roman', 'serif'],
                fontWeight: FontWeight.w700,
                fontSize: compact ? 20 : 22,
                letterSpacing: -0.6,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Decorative bridge silhouette for the desktop navigation footer.
class EngiBridgeDecoration extends StatelessWidget {
  const EngiBridgeDecoration({super.key});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        height: 78,
        width: double.infinity,
        child: CustomPaint(
          painter: _BridgePainter(
            EngiColors.canvas.withValues(alpha: 0.18),
            accent: EngiColors.canvas.withValues(alpha: 0.10),
            lineWidth: 0.65,
          ),
        ),
      ),
    );
  }
}

class _BridgePainter extends CustomPainter {
  const _BridgePainter(this.color, {
    this.accent = EngiColors.accent,
    this.lineWidth = 1.8,
  });
  final Color color;
  final Color accent;
  final double lineWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 44 < size.height / 34
        ? size.width / 44 : size.height / 34;
    canvas.save();
    canvas.translate((size.width - 44 * scale) / 2,
        (size.height - 34 * scale) / 2);
    canvas.scale(scale);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = lineWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final bridge = Path()
      ..moveTo(2, 27)..lineTo(42, 27)
      ..moveTo(11, 30)..lineTo(11, 5)
      ..moveTo(33, 30)..lineTo(33, 5)
      ..moveTo(2, 17)..lineTo(11, 8)
      ..quadraticBezierTo(22, 32, 33, 8)
      ..lineTo(42, 17);
    canvas.drawPath(bridge, stroke);
    for (final x in [16.0, 22.0, 28.0]) {
      final t = (x - 11) / 22;
      final y = 8 + 48 * t * (1 - t);
      canvas.drawLine(Offset(x, y), Offset(x, 27), stroke);
    }
    canvas.drawLine(const Offset(2, 31), const Offset(42, 31),
        stroke..color = accent..strokeWidth = lineWidth);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BridgePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.accent != accent ||
      oldDelegate.lineWidth != lineWidth;
}
