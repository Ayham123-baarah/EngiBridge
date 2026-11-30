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
        const Center(child: EngiBrand(vertical: true)),
        const SizedBox(height: 8),
        Center(child: Text('BUILD · CONNECT · INNOVATE', style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 1.5, color: theme.colorScheme.secondary))),
        const SizedBox(height: 14),
        Divider(color: theme.colorScheme.outlineVariant.withValues(alpha: .5)),
        const SizedBox(height: 12),
        Text(isSignUp ? 'Create an account' : 'Welcome back.',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: theme.colorScheme.primary)),
        const SizedBox(height: 6),
        Text(isSignUp ? 'Join the engineering community.' : 'Sign in to your engineering workspace.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant)),
      ],
    );
  }
}
