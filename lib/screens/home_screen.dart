import 'package:flutter/material.dart';

import '../design_system/design_tokens.dart';

/// Functional home dashboard. Navigation callbacks come from MainShell,
/// keeping routing and authentication out of the presentation layer.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onNavigate});

  final ValueChanged<int> onNavigate;

  Widget _hero(BuildContext context, bool wide) {
    final headline = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.20),
            ),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.bolt_rounded, color: Color(0xFF71EEE1), size: 16),
              SizedBox(width: 6),
              Text(
                'YOUR ENGINEERING WORKSPACE',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.15,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Text(
          'Great ideas.\nBetter engineering.',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            height: 1.11,
            letterSpacing: -1.4,
            fontSize: wide ? 39 : 31,
          ),
        ),
        const SizedBox(height: EngiSpace.md),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: const Text(
            'Discover components, explore project concepts, and bring '
            'your next build together in one place.',
            style: TextStyle(
              color: Color(0xFFD6E2FF),
              fontSize: 15,
              height: 1.55,
            ),
          ),
        ),
        const SizedBox(height: EngiSpace.lg),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton.icon(
              onPressed: () => onNavigate(2),
              icon: const Icon(Icons.memory_outlined, size: 18),
              label: const Text('Explore components'),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: EngiColors.navy,
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => onNavigate(1),
              icon: const Icon(Icons.view_in_ar_outlined, size: 18),
              label: const Text('View projects'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: BorderSide(
                  color: Colors.white.withValues(alpha: 0.65),
                ),
              ),
            ),
          ],
        ),
      ],
    );

    final visual = Container(
      constraints: const BoxConstraints(maxWidth: 285),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(EngiRadius.lg),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.22),
        ),
      ),
      padding: const EdgeInsets.all(EngiSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 34,
                width: 34,
                decoration: BoxDecoration(
                  color: const Color(0xFF71EEE1).withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.hub_outlined,
                  color: Color(0xFF8DF2E6),
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'ENGIBRIDGE',
                  style: TextStyle(
                    color: Colors.white,
                    letterSpacing: 1.3,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          const Text(
            'Discover',
            style: TextStyle(color: Color(0xFFD6E2FF), fontSize: 12),
          ),
          const SizedBox(height: 7),
          const Text(
            'Plan. Connect. Build.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 18),
          for (final item in const <(IconData, String)>[
            (Icons.memory_outlined, 'Component catalog'),
            (Icons.view_in_ar_outlined, 'Engineering projects'),
            (Icons.auto_awesome_outlined, 'AI tools preview'),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 11),
              child: Row(
                children: [
                  Icon(item.$1, color: const Color(0xFF8DF2E6), size: 17),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      item.$2,
                      style: const TextStyle(
                        color: Color(0xFFE6EDFF),
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.check_circle_outline,
                    color: Color(0xFFB4C6E8),
                    size: 16,
                  ),
                ],
              ),
            ),
        ],
      ),
    );

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF132A61),
            Color(0xFF244FCB),
            Color(0xFF206DBD),
          ],
        ),
        borderRadius: BorderRadius.circular(EngiRadius.lg),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -130,
            right: -90,
            child: Container(
              height: 340,
              width: 340,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.06),
              ),
            ),
          ),
          Positioned(
            bottom: -130,
            left: 170,
            child: Container(
              height: 240,
              width: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF5EEAD4).withValues(alpha: 0.09),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(wide ? 38 : 25),
            child: wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(child: headline),
                      const SizedBox(width: 24),
                      visual,
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      headline,
                      const SizedBox(height: 28),
                      visual,
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _featureCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String description,
    required String action,
    required int destination,
    bool preview = false,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(EngiRadius.md),
      child: InkWell(
        onTap: () => onNavigate(destination),
        borderRadius: BorderRadius.circular(EngiRadius.md),
        child: Container(
          padding: const EdgeInsets.all(EngiSpace.lg),
          decoration: BoxDecoration(
            border: Border.all(color: scheme.outlineVariant),
            borderRadius: BorderRadius.circular(EngiRadius.md),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(EngiRadius.sm),
                    ),
                    child: Icon(icon, color: scheme.primary),
                  ),
                  const Spacer(),
                  if (preview)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.secondary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'IN PROGRESS',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                title,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                description,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Text(
                    action,
                    style: TextStyle(
                      color: scheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    Icons.arrow_forward_rounded,
                    color: scheme.primary,
                    size: 18,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return LayoutBuilder(
      builder: (context, viewport) {
        final padding = viewport.maxWidth < 600
            ? EngiSpace.md
            : EngiSpace.xl;

        return SingleChildScrollView(
          padding: EdgeInsets.all(padding),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'DASHBOARD',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.primary,
                      letterSpacing: 2.0,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Welcome to EngiBridge',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.7,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Your workspace for turning ideas into engineering projects.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: EngiSpace.lg),
                  _hero(context, viewport.maxWidth >= 820),
                  const SizedBox(height: EngiSpace.xl),
                  Text(
                    'Explore your workspace',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Everything you need to start your next build.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 19),
                  LayoutBuilder(
                    builder: (context, area) {
                      final width = area.maxWidth;
                      final columns = width >= 900 ? 3 : width >= 540 ? 2 : 1;
                      final cardWidth = (width - (columns - 1) * 16) / columns;
                      return Wrap(
                        spacing: 16,
                        runSpacing: 16,
                        children: [
                          SizedBox(
                            width: cardWidth,
                            child: _featureCard(
                              context,
                              icon: Icons.memory_outlined,
                              title: 'Electronic Components',
                              description: 'Search the engineering catalog, compare components, and explore specifications.',
                              action: 'Browse catalog',
                              destination: 2,
                            ),
                          ),
                          SizedBox(
                            width: cardWidth,
                            child: _featureCard(
                              context,
                              icon: Icons.view_in_ar_outlined,
                              title: 'Engineering Projects',
                              description: 'Explore project concepts and discover ideas for your next hardware build.',
                              action: 'Browse projects',
                              destination: 1,
                              preview: true,
                            ),
                          ),
                          SizedBox(
                            width: cardWidth,
                            child: _featureCard(
                              context,
                              icon: Icons.auto_awesome_outlined,
                              title: 'AI Engineering Tools',
                              description: 'Preview upcoming tools for planning, component identification, and compatibility.',
                              action: 'See AI tools',
                              destination: 3,
                              preview: true,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: EngiSpace.xl),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(EngiSpace.lg),
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      border: Border.all(color: scheme.outlineVariant),
                      borderRadius: BorderRadius.circular(EngiRadius.md),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.lightbulb_outline_rounded,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: EngiSpace.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Building EngiBridge together',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                'The component catalog is available now. '
                                'Projects, Marketplace, and AI features '
                                'are being developed step by step.',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: EngiSpace.lg),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
