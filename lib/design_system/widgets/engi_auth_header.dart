import 'package:flutter/material.dart';
import 'engi_brand.dart';

class EngiAuthHeader extends StatelessWidget {
  const EngiAuthHeader({super.key, required this.isSignUp, this.modeProgress});
  final bool isSignUp;
  final double? modeProgress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = modeProgress ?? (isSignUp ? 1.0 : 0.0);
    double between(double a, double b) => a + (b - a) * progress;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Center(child: EngiBrand(vertical: true)),
        const SizedBox(height: 8),
        Center(child: Text('BUILD · CONNECT · INNOVATE', style: theme.textTheme.bodyMedium?.copyWith(letterSpacing: 0, color: theme.colorScheme.onSurfaceVariant, fontSize: 16))),
        SizedBox(height: between(20, 5)),
        Divider(height: between(16, 8), color: theme.colorScheme.outlineVariant.withValues(alpha: .5)),
        SizedBox(height: between(18, 4)),
        AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 220),
          layoutBuilder: (current, previous) => Stack(alignment: Alignment.centerLeft, children: [...previous, if (current != null) current]),
          child: Text(isSignUp ? 'Create an account' : 'Welcome back.', key: ValueKey(isSignUp),
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w600, fontSize: 28,
            color: theme.colorScheme.primary)),
        ),
        ClipRect(
          child: Align(
            alignment: Alignment.topLeft,
            heightFactor: 1 - progress,
            child: Opacity(
              opacity: 1 - progress,
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Sign in to your engineering workspace.',
                  textAlign: TextAlign.left,
                  style: theme.textTheme.bodyMedium?.copyWith(fontSize: 16,
                    color: theme.colorScheme.onSurfaceVariant)),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
