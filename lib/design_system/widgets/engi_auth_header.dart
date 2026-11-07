import 'package:flutter/material.dart';

import '../design_tokens.dart';

/// Lightweight branded header for authentication screens.
/// Keeps visual branding separate from authentication/business logic.
class EngiAuthHeader extends StatelessWidget {
  const EngiAuthHeader({
    super.key,
    required this.isSignUp,
  });

  final bool isSignUp;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: scheme.primary.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(EngiRadius.md),
            border: Border.all(
              color: scheme.primary.withValues(alpha: 0.16),
            ),
          ),
          child: Icon(
            Icons.precision_manufacturing_outlined,
            size: 32,
            color: scheme.primary,
          ),
        ),
        const SizedBox(height: EngiSpace.lg),
        Text(
          'ENGIBRIDGE',
          textAlign: TextAlign.center,
          style: text.labelMedium?.copyWith(
            color: scheme.primary,
            fontWeight: FontWeight.w700,
            letterSpacing: 2.6,
          ),
        ),
        const SizedBox(height: EngiSpace.sm),
        Text(
          isSignUp ? 'Create your account' : 'Welcome back',
          textAlign: TextAlign.center,
          style: text.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
          ),
        ),
        const SizedBox(height: EngiSpace.sm),
        Text(
          isSignUp
              ? 'Join the engineering community and start building.'
              : 'Sign in to explore projects and engineering components.',
          textAlign: TextAlign.center,
          style: text.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
            height: 1.5,
          ),
        ),
      ],
    );
  }
}
