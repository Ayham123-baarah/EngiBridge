import 'package:flutter/material.dart';

import '../design_tokens.dart';

/// Engineering bridge mark with a copper arch and a compact EB monogram.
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
    final theme = Theme.of(context);
    final foreground = onBrown ? EngiColors.canvas : theme.colorScheme.onSurface;
    final background = onBrown ? EngiColors.primary : Colors.transparent;
    final copper = theme.brightness == Brightness.dark || onBrown
        ? EngiColors.darkAction : EngiColors.accent;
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
                border: Border.all(color: copper.withValues(alpha: .25)),
              ),
              child: CustomPaint(painter: _BridgePainter(foreground, accent: copper)),
            ),
            SizedBox(height: compact ? 6 : 10),
            Text('EngiBridge', style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              color: foreground, fontFamily: 'Manrope', fontWeight: FontWeight.w700,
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
              border: Border.all(color: copper.withValues(alpha: .25)),
            ),
            padding: const EdgeInsets.all(5),
            child: compact && showMonogram
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Expanded(
                        child: CustomPaint(
                          painter: _BridgePainter(foreground, accent: copper),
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
                : CustomPaint(painter: _BridgePainter(foreground, accent: copper)),
          ),
          if (!markOnly) SizedBox(width: compact ? 8 : 10),
          if (!markOnly) Flexible(
            child: Text(
              'EngiBridge',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: foreground,
                fontFamily: 'Manrope',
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
            Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.18),
            accent: Theme.of(context).colorScheme.primary.withValues(alpha: 0.18),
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

    // Two towers, tension cables and the rising copper deck.
    final bridge = Path()
      ..moveTo(4, 24)..lineTo(4, 20)..lineTo(14, 8)
      ..lineTo(14, 25)
      ..moveTo(14, 4)..lineTo(14, 8)
      ..lineTo(22, 16)..lineTo(30, 8)
      ..lineTo(30, 25)
      ..moveTo(30, 4)..lineTo(30, 8)
      ..lineTo(40, 20)..lineTo(40, 24)
      ..moveTo(8, 21)..lineTo(14, 12)
      ..moveTo(18, 14)..lineTo(18, 25)
      ..moveTo(22, 16)..lineTo(22, 24)
      ..moveTo(26, 14)..lineTo(26, 25)
      ..moveTo(36, 21)..lineTo(30, 12);
    canvas.drawPath(bridge, stroke);
    final deck = Path()..moveTo(2, 30)
      ..quadraticBezierTo(22, 19, 42, 30);
    canvas.drawPath(deck, stroke..color = accent..strokeWidth = lineWidth * 1.45);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BridgePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.accent != accent ||
      oldDelegate.lineWidth != lineWidth;
}
