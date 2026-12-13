import 'package:flutter/material.dart';
import '../design_tokens.dart';

class EngiDetailsPanel extends StatelessWidget {
  const EngiDetailsPanel({super.key, required this.child, this.padding = EdgeInsets.zero,
    this.color = const Color(0xFFFFFBF3)});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero, color: color == const Color(0xFFFFFBF3) && Theme.of(context).brightness == Brightness.dark
      ? Theme.of(context).colorScheme.surface : color, clipBehavior: Clip.antiAlias,
    child: Padding(padding: padding, child: child),
  );
}

class EngiDetailsPair extends StatelessWidget {
  const EngiDetailsPair({super.key, required this.left, required this.right,
    this.equalHeight = false, this.wide = true,
    this.leftFlex = 5, this.rightFlex = 6});
  final Widget left, right;
  final bool equalHeight, wide;
  final int leftFlex, rightFlex;
  @override
  Widget build(BuildContext context) {
    if (!wide) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [left, const SizedBox(height: 16), right]);
    }
    final row = Row(crossAxisAlignment: equalHeight
      ? CrossAxisAlignment.stretch : CrossAxisAlignment.start, children: [
      Expanded(flex: leftFlex, child: left),
      const SizedBox(width: 20),
      Expanded(flex: rightFlex, child: right),
    ]);
    return equalHeight ? IntrinsicHeight(child: row) : row;
  }
}

class EngiDetailsBreadcrumb extends StatelessWidget {
  const EngiDetailsBreadcrumb({super.key, required this.children, this.alignToContent = false});
  final List<Widget> children;
  final bool alignToContent;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, area) {
    final inset = alignToContent
      ? ((area.maxWidth - EngiContent.maxWidth) / 2).clamp(16.0, double.infinity).toDouble()
      : 24.0;
    return Padding(padding: EdgeInsets.fromLTRB(inset, 8, inset, 0),
      child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: children));
  });
}

