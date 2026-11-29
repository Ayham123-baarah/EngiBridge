import 'package:flutter/material.dart';
import '../design_tokens.dart';
import 'engi_hover.dart';

/// Stable local illustrations: category art never depends on product photos.
class EngiCategoryArt extends StatelessWidget {
  const EngiCategoryArt({super.key, required this.name});
  final String name;

  static String kindFor(String name) {
    final n = name.toLowerCase();
    if (n.contains('arduino') || n.contains('microcontroller') || n.contains('board')) return 'board';
    if (n.contains('sensor')) return 'sensor';
    if (n.contains('motor') && n.contains('driver')) return 'driver';
    if (n.contains('motor') || n.contains('actuator')) return 'motor';
    if (n.contains('power') || n.contains('batter')) return 'power';
    if (n.contains('communication') || n.contains('wireless')) return 'radio';
    if (n.contains('display') || n.contains('input')) return 'display';
    if (n.contains('wire') || n.contains('connector')) return 'wire';
    if (n.contains('mechanical')) return 'mechanical';
    if (n.contains('electronic') || n.contains('passive')) return 'electronic';
    return 'other';
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: DecoratedBox(
      decoration: const BoxDecoration(gradient: LinearGradient(
        begin: Alignment.topLeft, end: Alignment.bottomRight,
        colors: [Color(0xFFFFF8E9), Color(0xFFEAD8B6)])),
      child: EngiHover(scale: 1.07, child: CustomPaint(
        painter: _CategoryPainter(kindFor(name)), child: const SizedBox.expand())),
    ),
  );
}

class _CategoryPainter extends CustomPainter {
  const _CategoryPainter(this.kind);
  final String kind;
  static const teal = EngiColors.accentDark;
  static const brown = EngiColors.primary;
  static const gold = Color(0xFFB28B53);
  static const cream = Color(0xFFFFF5DF);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = (size.width / 144 < size.height / 94) ? size.width / 144 : size.height / 94;
    canvas.save();
    canvas.translate((size.width - 144 * scale) / 2, (size.height - 94 * scale) / 2);
    canvas.scale(scale);
    final fill = Paint();
    final stroke = Paint()..style = PaintingStyle.stroke..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round;
    void box(double x, double y, double w, double h, Color c, [double radius = 3]) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x,y,w,h), Radius.circular(radius)), fill..color=c);
    }
    void circle(double x,double y,double r,Color c) =>
      canvas.drawCircle(Offset(x,y),r,fill..color=c);
    void line(List<Offset> pts, Color c, [double width = 1.5]) {
      final path = Path()..moveTo(pts.first.dx,pts.first.dy);
      for (final pt in pts.skip(1)) { path.lineTo(pt.dx,pt.dy); }
      canvas.drawPath(path,stroke..color=c..strokeWidth=width);
    }
    void chip(double x,double y,double w,double h) {
      box(x,y,w,h,brown);
      for(var i=0;i<4;i++) {
        final py=y+3+i*(h-6)/3;
        line([Offset(x-5,py),Offset(x,py)],gold,2);
        line([Offset(x+w,py),Offset(x+w+5,py)],gold,2);
      }
      circle(x+4,y+4,1.2,cream);
    }
    canvas.drawOval(const Rect.fromLTWH(28,72,88,9), fill..color=brown.withValues(alpha:.09));
    for(final x in [12.0,132.0]) {
      line([Offset(x,10),Offset(x,26),Offset(x<72?25:119,26)],gold.withValues(alpha:.3));
      circle(x,10,1.7,gold.withValues(alpha:.45));
    }
    switch(kind) {
      case 'board':
        box(30,22,84,48,teal,6);
        box(25,34,13,22,gold);
        box(34,30,13,11,cream);
        chip(59,36,30,19);
        for(var i=0;i<10;i++) {
          circle(42+i*6.7,27,1.8,cream);
          circle(42+i*6.7,65,1.8,cream);
        }
        box(94,36,13,13,cream);
        break;
      case 'sensor':
        box(25,28,94,35,teal,5);
        for(final x in [48.0,96.0]) {
          circle(x,45,17,gold);
          circle(x,45,14,cream);
          circle(x,45,10,brown);
          circle(x,45,6,teal);
        }
        for(var i=0;i<4;i++) { line([Offset(64+i*5.0,63),Offset(64+i*5.0,73)],gold,2); }
        break;
      case 'motor':
        box(34,30,65,40,teal,6);
        box(43,25,46,10,brown);
        box(39,38,55,12,cream);
        circle(100,49,12,gold);
        circle(100,49,7,brown);
        line(const [Offset(100,49),Offset(121,49)],gold,5);
        line(const [Offset(34,52),Offset(24,52),Offset(18,66)],brown,2.5);
        break;
      case 'driver':
        box(42,20,60,53,teal,5);
        chip(60,35,24,22);
        for(var i=0;i<7;i++) {
          circle(48+i*8.0,25,1.8,cream);
          circle(48+i*8.0,68,1.8,cream);
        }
        box(46,32,7,28,gold);
        box(91,32,7,28,gold);
        break;
      case 'power':
        box(37,23,67,49,teal,7);
        box(104,36,8,23,gold);
        box(43,29,55,37,cream,4);
        box(46,32,35,31,teal,2);
        line(const [Offset(92,42),Offset(92,54)],brown,2);
        line(const [Offset(86,48),Offset(98,48)],brown,2);
        break;
      case 'radio':
        box(30,27,84,38,teal,5);
        chip(65,37,23,17);
        line(const [Offset(36,34),Offset(51,34),Offset(51,57),Offset(36,57),Offset(36,41),Offset(44,41),Offset(44,50)],gold,2);
        for(var i=0;i<4;i++) { circle(107,34+i*7.0,1.8,cream); }
        break;
      case 'display':
        box(26,24,92,48,teal,5);
        box(33,30,78,32,brown,3);
        box(38,34,68,24,const Color(0xFFB8D4BA),2);
        for(var i=0;i<7;i++) { box(42+i*8.5,40,4,6,teal,1); box(42+i*8.5,49,4,6,teal,1); }
        for(var i=0;i<8;i++) { circle(43+i*8.0,68,1.6,cream); }
        break;
      case 'wire':
        for(var i=0;i<5;i++) {
          final x=33+i*9.0;
          final c=[teal,brown,gold,const Color(0xFF4B7079),const Color(0xFFB36342)][i];
          line([Offset(x,29),Offset(x,43),Offset(x+25,58),Offset(x+25,67)],c,4);
          box(x-3,21,6,13,brown,1);
          box(x+22,63,6,11,brown,1);
        }
        break;
      case 'mechanical':
        for(final x in [48.0,94.0]) {
          circle(x,47,23,brown);
          for(var i=0;i<8;i++) {
            final xx=x+[-20.0,-14.0,0.0,14.0,20.0,14.0,0.0,-14.0][i];
            final yy=47+[-0.0,-14.0,-20.0,-14.0,0.0,14.0,20.0,14.0][i];
            circle(xx,yy,5,gold);
          }
          circle(x,47,17,gold);
          circle(x,47,10,cream);
          circle(x,47,6,brown);
        }
        break;
      case 'electronic':
        line(const [Offset(17,47),Offset(38,47)],gold,3);
        line(const [Offset(68,47),Offset(86,47)],gold,3);
        box(37,39,32,16,cream,6);
        for(final x in [44.0,51.0,58.0]) { box(x,39,3,16,brown,0); }
        box(93,29,26,27,teal,5);
        box(97,26,18,5,gold);
        line(const [Offset(99,56),Offset(99,72)],gold,2);
        line(const [Offset(113,56),Offset(113,72)],gold,2);
        break;
      default:
        box(41,20,62,54,teal,6);
        chip(58,33,28,27);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CategoryPainter oldDelegate) => kind != oldDelegate.kind;
}
