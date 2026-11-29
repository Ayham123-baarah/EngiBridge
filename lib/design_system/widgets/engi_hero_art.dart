import 'package:flutter/material.dart';
import '../design_tokens.dart';

/// Lightweight, original engineering artwork. No downloaded images or animation.
class EngiHeroArt extends StatelessWidget {
  const EngiHeroArt({super.key, required this.scene});
  final int scene;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(child: CustomPaint(
      painter: _HeroPainter(scene), child: const SizedBox.expand())));
}

class _HeroPainter extends CustomPainter {
  const _HeroPainter(this.scene);
  final int scene;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.drawRect(bounds, Paint()..shader = const LinearGradient(
      begin: Alignment.topLeft, end: Alignment.bottomRight,
      colors: [Color(0xFF102D2B), Color(0xFF146B67), Color(0xFF332219)],
    ).createShader(bounds));
    final scale = (size.width / 440).clamp(0.0, size.height / 240).toDouble();
    canvas.save();
    canvas.translate((size.width - 440 * scale) / 2, (size.height - 240 * scale) / 2);
    canvas.scale(scale);
    final grid = Paint()..color = Colors.white.withValues(alpha: .065)..strokeWidth = 1;
    for (var x = 0; x <= 440; x += 22) {
      canvas.drawLine(Offset(x.toDouble(), 0), Offset(x.toDouble(), 240), grid);
    }
    for (var y = 0; y <= 240; y += 22) {
      canvas.drawLine(Offset(0, y.toDouble()), Offset(440, y.toDouble()), grid);
    }
    final gold = Paint()..color = EngiColors.canvas..strokeWidth = 2
      ..style = PaintingStyle.stroke..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round;
    final teal = Paint()..color = EngiColors.accent..strokeWidth = 2
      ..style = PaintingStyle.stroke..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round;
    final quiet = Paint()..color = EngiColors.canvas.withValues(alpha: .24)
      ..strokeWidth = 1..style = PaintingStyle.stroke;
    final fill = Paint()..color = const Color(0xFF193D3B);
    void line(List<Offset> points, Paint paint) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final p in points.skip(1)) { path.lineTo(p.dx, p.dy); }
      canvas.drawPath(path, paint);
    }
    void panel(Rect rect, double radius) {
      final box = RRect.fromRectAndRadius(rect, Radius.circular(radius));
      canvas.drawRRect(box, fill);
      canvas.drawRRect(box, gold);
    }
    void node(Offset p, double radius) {
      canvas.drawCircle(p, radius, fill);
      canvas.drawCircle(p, radius, teal);
      canvas.drawCircle(p, radius * .38, Paint()..color = EngiColors.canvas);
    }
    for (final p in [const Offset(40, 40), const Offset(400, 40),
      const Offset(40, 200), const Offset(400, 200)]) {
      canvas.drawCircle(p, 3, quiet);
    }
    if (scene == 1) {
      // Articulated robot, joints, workbench and blueprint dimension lines.
      panel(const Rect.fromLTWH(105, 186, 232, 20), 5);
      panel(const Rect.fromLTWH(148, 165, 76, 21), 4);
      final joints = [const Offset(186, 166), const Offset(156, 98),
        const Offset(224, 49), const Offset(293, 92)];
      for (var i = 0; i < joints.length - 1; i++) {
        canvas.drawLine(joints[i], joints[i+1], Paint()..color = EngiColors.canvas
          ..strokeWidth = 23..strokeCap = StrokeCap.round);
        canvas.drawLine(joints[i], joints[i+1], Paint()..color = const Color(0xFF285D59)
          ..strokeWidth = 18..strokeCap = StrokeCap.round);
      }
      for (final p in joints) { node(p, 13); }
      line([joints.last, const Offset(310, 110), const Offset(310, 127)], gold);
      line([const Offset(298, 119), const Offset(298, 142), const Offset(306, 150)], teal);
      line([const Offset(322, 119), const Offset(322, 142), const Offset(314, 150)], teal);
      panel(const Rect.fromLTWH(291, 158, 38, 27), 3);
      line([const Offset(77, 49), const Offset(77, 186), const Offset(96, 186)], quiet);
      line([const Offset(68, 49), const Offset(87, 49)], quiet);
      for (var i = 0; i < 5; i++) {
        final y = 63.0 + i * 18;
        line([Offset(350, y), Offset(380 - (i % 2) * 12, y)], quiet);
      }
    } else if (scene == 2) {
      // Processor package with traces, pads and concentric circuit layers.
      for (var i = 0; i < 7; i++) {
        final y = 70.0 + i * 16;
        final x = 172.0 + i * 16;
        final edge = 51.0 + (i % 3) * 15;
        line([Offset(156,y), Offset(118,y), Offset(100,y-10), Offset(edge,y-10)], i.isEven ? teal : gold);
        line([Offset(284,y), Offset(322,y), Offset(340,y+10), Offset(440-edge,y+10)], i.isEven ? gold : teal);
        line([Offset(x,55), Offset(x,31 - (i % 2)*10)], quiet);
        line([Offset(x,185), Offset(x,209 + (i % 2)*10)], quiet);
        node(Offset(edge,y-10), 3);
        node(Offset(440-edge,y+10), 3);
      }
      panel(const Rect.fromLTWH(156,55,128,130), 12);
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(170,69,100,102), const Radius.circular(8)), teal);
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(181,80,78,80), const Radius.circular(5)), quiet);
      final text = TextPainter(text: const TextSpan(text: 'AI', style: TextStyle(
        color: EngiColors.canvas, fontSize: 36, fontWeight: FontWeight.w700)),
        textDirection: TextDirection.ltr)..layout();
      text.paint(canvas, Offset(220-text.width/2,120-text.height/2));
      text.dispose();
    } else {
      // Connected workspace: four member nodes around a shared engineering board.
      final nodes = [const Offset(88,55), const Offset(352,55),
        const Offset(88,185), const Offset(352,185)];
      for (final p in nodes) {
        line([p, Offset(p.dx < 220 ? 147 : 293,p.dy),
          Offset(p.dx < 220 ? 166 : 274,120), const Offset(220,120)], quiet);
        canvas.drawCircle(p, 29, fill);
        canvas.drawCircle(p, 29, teal);
        canvas.drawCircle(p.translate(0,-7), 8, gold);
        canvas.drawArc(Rect.fromCenter(center: p.translate(0,14), width: 32, height: 25),
          3.14159, 3.14159, false, gold);
      }
      panel(const Rect.fromLTWH(162,76,116,88), 10);
      canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(183,93,74,47),
        const Radius.circular(4)), teal);
      line([const Offset(193,117), const Offset(205,106), const Offset(217,124),
        const Offset(231,105), const Offset(247,116)], gold);
      line([const Offset(205,150), const Offset(235,150)], quiet);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _HeroPainter oldDelegate) => scene != oldDelegate.scene;
}
