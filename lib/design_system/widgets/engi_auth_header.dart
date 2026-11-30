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
        const EngiBrand(),
        const SizedBox(height: 20),
        Text(isSignUp ? 'Create an account' : 'Sign in',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontFamily: 'EngiSerif', fontFamilyFallback: const ['Georgia', 'serif'], fontWeight: FontWeight.w700,
            color: theme.colorScheme.primary)),
        const SizedBox(height: 8),
        Text(isSignUp ? 'Join the engineering community and bring your ideas to life.' : 'Welcome back. Pick up where you left off.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant)),
      ],
    );
  }
}
