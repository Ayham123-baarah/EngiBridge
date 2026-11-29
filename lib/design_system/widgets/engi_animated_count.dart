import 'package:flutter/material.dart';

/// Animate actual data values, not decorative or fabricated statistics.
class EngiAnimatedCount extends StatelessWidget {
  const EngiAnimatedCount({super.key, required this.value, this.style});
  final int value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return Text('$value', style: style);
    return Semantics(label: '$value', child: ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: value.toDouble()),
        duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic,
        builder: (context, current, _) => Text('${current.round()}', style: style),
      ),
    ));
  }
}
