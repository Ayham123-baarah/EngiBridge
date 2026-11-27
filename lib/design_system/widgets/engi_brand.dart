import 'package:flutter/material.dart';

import '../design_tokens.dart';

/// Original line-drawn bridge and a compact EB monogram.
/// Both variants are rendered in Flutter, without an image or font dependency.
class EngiBrand extends StatelessWidget {
  const EngiBrand({
    super.key,
    this.onBrown = false,
    this.compact = false,
  });

  final bool onBrown;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final foreground = onBrown ? EngiColors.canvas : EngiColors.primary;
    final background = onBrown ? EngiColors.primary : EngiColors.surface;
    return Semantics(
      label: 'EngiBridge',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: compact ? 34 : 48,
            height: compact ? 34 : 48,
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(EngiRadius.sm),
              border: Border.all(color: foreground.withValues(alpha: 0.45)),
            ),
            padding: const EdgeInsets.all(5),
            child: compact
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
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              'EngiBridge',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: foreground,
                fontFamily: 'Georgia',
                fontFamilyFallback: const ['Times New Roman', 'serif'],
                fontWeight: FontWeight.w700,
                fontSize: compact ? 20 : 25,
                letterSpacing: -0.6,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BridgePainter extends CustomPainter {
  const _BridgePainter(this.color);
  final Color color;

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
      ..strokeWidth = 1.8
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
        stroke..color = EngiColors.accent..strokeWidth = 2);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BridgePainter oldDelegate) =>
      oldDelegate.color != color;
}
