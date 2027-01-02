import 'package:flutter/material.dart';

import '../l10n/engi_localization.dart';
import '../models/advisor_result.dart';

const levelLabels = {
  'BEGINNER': 'Beginner',
  'INTERMEDIATE': 'Intermediate',
  'ADVANCED': 'Advanced',
};

class AdvisorResults extends StatelessWidget {
  const AdvisorResults({
    super.key,
    required this.result,
    required this.onEdit,
    required this.onPlan,
    this.onOpenSource,
  });
  final AdvisorResult result;
  final VoidCallback onEdit;
  final ValueChanged<ProjectIdea> onPlan;
  final Future<void> Function(AdvisorSource)? onOpenSource;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final message = switch (result.grounding) {
      Grounding.verified => 'Linked records were public when checked. Verify costs, suitability and availability before building.',
      Grounding.contextOnly => 'Related records informed the search. No references could be verified for these ideas.',
      Grounding.noMatches =>
        'No matching records found. These ideas are general AI suggestions.',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          children: [
            EngiText(
              'Your project ideas',
              style: theme.textTheme.headlineSmall,
            ),
            TextButton.icon(
              onPressed: onEdit,
              icon: const Icon(Icons.tune),
              label: const EngiText('Edit preferences'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        EngiText(message),
        const SizedBox(height: 6),
        EngiText(
          'AI suggestions and time estimates may be wrong.',
          style: theme.textTheme.bodySmall,
        ),
        for (final (index, idea) in result.ideas.indexed)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: _idea(context, idea, index + 1),
          ),
      ],
    );
  }

  Widget _idea(BuildContext context, ProjectIdea idea, int number) {
    final theme = Theme.of(context);
    final arabic = result.language == 'ar';
    final direction = arabic ? TextDirection.rtl : TextDirection.ltr;
    final separator = arabic ? '، ' : ', ';
    final details = {
      'Why it fits': idea.fit,
      'Required skills': idea.requiredSkills.join(separator),
      if (idea.componentTypes.isNotEmpty)
        'Component types': idea.componentTypes.join(separator),
      'Technical challenges': idea.challenges.join(separator),
      'Key risks': idea.risks.join(separator),
    };
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: theme.colorScheme.primaryContainer,
                  foregroundColor: theme.colorScheme.onPrimaryContainer,
                  child: Text('$number'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    idea.title,
                    style: theme.textTheme.titleLarge,
                    textDirection: direction,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                EngiText(
                  levelLabels[idea.difficulty]!,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.secondary,
                  ),
                ),
                Text(
                  '${context.tr("Estimated weeks")} · ${idea.estimatedWeeks}',
                  style: theme.textTheme.labelLarge,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              idea.summary,
              textDirection: direction,
              style: theme.textTheme.bodyLarge,
            ),
            for (final entry in details.entries) ...[
              const SizedBox(height: 12),
              EngiText(entry.key, style: theme.textTheme.titleSmall),
              Text(entry.value, textDirection: direction),
            ],
            const Divider(height: 28),
            if (idea.sources.isEmpty)
              EngiText(
                'No verified references for this idea.',
                style: theme.textTheme.bodySmall,
              )
            else ...[
              EngiText(
                'Verified EngiBridge references',
                style: theme.textTheme.titleSmall,
              ),
              for (final source in idea.sources)
                AiSourceTile(source: source, onOpenSource: onOpenSource),
            ],
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: () => onPlan(idea),
              icon: const Icon(Icons.assignment_outlined),
              label: const EngiText('Plan this project'),
            ),
          ],
        ),
      ),
    );
  }
}

class AiSourceTile extends StatelessWidget {
  const AiSourceTile({super.key, required this.source, this.onOpenSource});
  final AdvisorSource source;
  final Future<void> Function(AdvisorSource)? onOpenSource;
  @override
  Widget build(BuildContext context) {
    final (label, icon) = switch (source.kind) {
      'PROJECT' => ('Project', Icons.folder_outlined),
      'CATALOG' => ('Catalog', Icons.memory),
      _ => ('Marketplace', Icons.storefront_outlined),
    };
    final detail = [
      context.tr(label),
      if (source.priceNis != null)
        '${source.priceNis} ${context.tr("NIS")}'
      else if (source.kind == 'CATALOG')
        context.tr('Price unknown'),
      if (source.quantity != null)
        '${context.tr("Available units")} · ${source.quantity}',
    ].join('  •  ');
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(source.name),
      subtitle: Text(detail),
      trailing: onOpenSource == null ? null : const Icon(Icons.arrow_forward),
      onTap: onOpenSource == null
          ? null
          : () async {
              try {
                await onOpenSource!(source);
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: EngiText('Reference unavailable.')),
                  );
                }
              }
            },
    );
  }
}
