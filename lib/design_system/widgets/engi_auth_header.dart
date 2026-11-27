import 'package:flutter/material.dart';
import '../design_tokens.dart';

class EngiAuthHeader extends StatelessWidget {
  const EngiAuthHeader({super.key, required this.isSignUp});
  final bool isSignUp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Container(
            width: 38, height: 38,
            decoration: BoxDecoration(
              color: EngiColors.primary,
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Icon(Icons.precision_manufacturing_outlined,
              color: EngiColors.canvas, size: 24),
          ),
          const SizedBox(width: 10),
          Text('EngiBridge', style: theme.textTheme.titleLarge?.copyWith(
            fontFamily: 'Georgia', fontWeight: FontWeight.w700,
            color: theme.colorScheme.primary)),
        ]),
        const SizedBox(height: 26),
        Text(isSignUp ? 'Create an account' : 'Sign in',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontFamily: 'Georgia', fontWeight: FontWeight.w700,
            color: theme.colorScheme.primary)),
        const SizedBox(height: 8),
        Text(isSignUp ? 'Join EngiBridge.' : 'Welcome back to EngiBridge.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant)),
      ],
    );
  }
}
