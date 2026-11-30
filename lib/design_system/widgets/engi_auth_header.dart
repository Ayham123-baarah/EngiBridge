import 'package:flutter/material.dart';
import 'engi_brand.dart';

class EngiAuthHeader extends StatelessWidget {
  const EngiAuthHeader({super.key, required this.isSignUp});
  final bool isSignUp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Center(child: EngiBrand()),
        const SizedBox(height: 8),
        Center(child: Text('BUILD · CONNECT · INNOVATE', style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 1.5, color: theme.colorScheme.secondary))),
        const SizedBox(height: 8),
        Divider(color: theme.colorScheme.outlineVariant.withValues(alpha: .5)),
        SizedBox(height: isSignUp ? 12 : 20),
        Text(isSignUp ? 'Create an account' : 'Welcome back.',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontFamily: 'EngiSerif', fontFamilyFallback: const ['Georgia', 'serif'], fontWeight: FontWeight.w700,
            color: theme.colorScheme.primary)),
        SizedBox(height: isSignUp ? 6 : 8),
        Text(isSignUp ? 'Join the engineering community and bring your ideas to life.' : 'Sign in to your engineering workspace.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant)),
      ],
    );
  }
}
