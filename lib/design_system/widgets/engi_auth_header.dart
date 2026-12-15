import '../../l10n/engi_localization.dart';
import 'package:flutter/material.dart';
import 'engi_brand.dart';

class EngiAuthHeader extends StatelessWidget {
  const EngiAuthHeader({super.key, required this.isSignUp, this.showBrand = true});
  final bool isSignUp;
  final bool showBrand;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showBrand) const EngiAuthBrand(),
        const SizedBox(height: 8),
        Divider(height: 10, color: theme.colorScheme.outlineVariant.withValues(alpha: .5)),
        const SizedBox(height: 8),
        EngiText(isSignUp ? 'Create an account' : 'Welcome back.',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w600, fontSize: 28,
            color: theme.colorScheme.primary)),
        if (!isSignUp) ...[
          const SizedBox(height: 6),
          EngiText('Sign in to your engineering workspace.',
            textAlign: TextAlign.start,
            style: theme.textTheme.bodyMedium?.copyWith(fontSize: 16,
              color: theme.colorScheme.onSurfaceVariant)),
        ],
      ],
    );
  }
}

class EngiAuthBrand extends StatelessWidget {
  const EngiAuthBrand({super.key, this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(child: EngiBrand(vertical: true, compact: compact)),
        SizedBox(height: compact ? 5 : 8),
        Center(
          child: EngiText(
            'BUILD · CONNECT · INNOVATE',
            style: theme.textTheme.bodyMedium?.copyWith(
              letterSpacing: 0,
              color: theme.colorScheme.onSurfaceVariant,
              fontSize: compact ? 13 : 16,
            ),
          ),
        ),
      ],
    );
  }
}
