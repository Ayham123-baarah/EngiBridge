import 'package:flutter/material.dart';

import '../l10n/engi_localization.dart';
import '../models/advisor_result.dart';
import '../models/planner_result.dart';
import 'advisor_results.dart';

class PlannerResults extends StatelessWidget {
  const PlannerResults({
    super.key,
    required this.plan,
    required this.estimate,
    required this.onToggle,
    required this.onEdit,
    this.onOpenSource,
  });
  final PlannerResult plan;
  final PlanEstimate estimate;
  final ValueChanged<PlanPart>? onToggle;
  final VoidCallback onEdit;
  final Future<void> Function(AdvisorSource)? onOpenSource;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme;
    final arabic = plan.language == 'ar';
    final direction = arabic ? TextDirection.rtl : TextDirection.ltr;
    final separator = arabic ? '، ' : ', ';
    final cost = estimate.cost;
    final parts = estimate.parts;
    final provisional = parts.any((p) => p.provisional);
    String tr(String label) => context.tr(label);
    String money(String value) => '\u2066$value ${tr("NIS")}\u2069';
    Widget prose(String text, {TextStyle? font}) =>
        Text(text, textDirection: direction, style: font);
    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 2),
      child: EngiText(text, style: style.titleSmall),
    );
    Widget facts(Map<String, String> fields) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in fields.entries) ...[
          label(entry.key),
          prose(entry.value),
        ],
      ],
    );
    Widget section(
      String title,
      IconData icon,
      List<Widget> children, {
      bool expanded = false,
    }) => Card(
      margin: const EdgeInsets.only(top: 12),
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        initiallyExpanded: expanded,
        leading: Icon(icon, color: theme.colorScheme.secondary),
        title: EngiText(title, style: style.titleMedium),
        childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
    Widget pairs(List<PlanPair> rows) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, row) in rows.indexed) ...[
          if (index > 0) const Divider(height: 24),
          prose('${index + 1}. ${row.$1}', font: style.titleSmall),
          const SizedBox(height: 4),
          prose(row.$2),
        ],
      ],
    );
    String weeks(Milestone step) =>
        '${tr("Week")} ${step.start}${step.start == step.end ? "" : "–${step.end}"}';
    Widget metric(String name, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 12,
        runSpacing: 4,
        children: [
          EngiText(name),
          Text(value, style: style.titleSmall),
        ],
      ),
    );
    Widget source(AdvisorSource s) =>
        AiSourceTile(source: s, onOpenSource: onOpenSource);
    Widget line(PlanPart part) {
      final status = switch (part.status) {
        'EXACT' => 'Exact record match',
        'POSSIBLE' => 'Possible match · check specifications',
        _ => 'No matching record found',
      };
      final product = part.product;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          prose(part.type, font: style.titleMedium),
          Wrap(
            spacing: 16,
            children: [
              Text('${tr("Quantity")} · ${part.quantity}'),
              EngiText(part.essential ? 'Essential' : 'Optional'),
            ],
          ),
          const SizedBox(height: 6),
          prose(part.purpose),
          prose(part.specification),
          const SizedBox(height: 8),
          EngiText(
            status,
            style: style.labelLarge?.copyWith(
              color: theme.colorScheme.secondary,
            ),
          ),
          if (product != null) source(product),
          if (part.reason == 'INSUFFICIENT_STOCK')
            const EngiText('Insufficient listing quantity.'),
          if (part.reason == 'UNKNOWN_PACK')
            const EngiText('Pack size unclear. Price excluded.'),
          if ((part.packSize ?? 0) > 1) ...[
            metric('Pieces per pack', part.packSize.toString()),
            metric('Packs needed', part.purchaseUnits.toString()),
          ],
          if (product?.priceNis != null && part.packSize != null)
            metric(
              part.packSize! > 1 ? 'Price per pack' : 'Unit price',
              money(product!.priceNis!),
            ),
          if (part.essential &&
              (part.reason == 'VERIFY_SPECS' || part.provisional))
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: const EngiText('Include in provisional estimate'),
              subtitle: const EngiText('Technical suitability is unconfirmed.'),
              value: part.provisional,
              onChanged: onToggle == null ? null : (_) => onToggle!(part),
            ),
          metric(
            'Line subtotal',
            part.subtotal == null
                ? tr('Excluded from estimate')
                : money(part.subtotal!),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          children: [
            EngiText('Project overview', style: style.headlineSmall),
            TextButton.icon(
              onPressed: onToggle == null ? null : onEdit,
              icon: const Icon(Icons.tune),
              label: const EngiText('Edit planning inputs'),
            ),
          ],
        ),
        Card(
          margin: const EdgeInsets.only(top: 8),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                prose(plan.title, font: style.titleLarge),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 16,
                  children: [
                    EngiText(
                      levelLabels[plan.difficulty]!,
                      style: style.labelLarge,
                    ),
                    Text('${tr("Estimated weeks")} · ${plan.weeks}'),
                  ],
                ),
                facts({
                  'Objective': plan.objective,
                  'Final deliverable': plan.deliverable,
                  'Technical approach': plan.approach,
                }),
                const SizedBox(height: 12),
                EngiText(
                  'AI suggestions and time estimates may be wrong.',
                  style: style.bodySmall,
                ),
              ],
            ),
          ),
        ),
        section('Implementation roadmap', Icons.route_outlined, [
          for (final step in plan.timeline)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 2,
                    child: Text(weeks(step), style: style.labelLarge),
                  ),
                  Expanded(
                    flex: 5,
                    child: prose(step.phase, font: style.titleSmall),
                  ),
                ],
              ),
            ),
        ], expanded: true),
        section('Weekly timeline', Icons.date_range_outlined, [
          for (final (index, step) in plan.timeline.indexed) ...[
            if (index > 0) const Divider(height: 28),
            Text(weeks(step), style: style.titleSmall),
            prose(step.objective, font: style.titleMedium),
            for (final task in step.tasks) prose('• $task'),
            label('Expected deliverable'),
            prose(step.deliverable),
          ],
        ]),
        section('Team responsibilities', Icons.groups_outlined, [
          pairs(plan.team),
        ]),
        section('Technical requirements', Icons.build_outlined, [
          facts({
            if (parts.isNotEmpty)
              'Hardware components': parts
                  .where((p) => p.essential)
                  .map((p) => p.type)
                  .join(separator),
            if (plan.software.isNotEmpty)
              'Software requirements': plan.software.join(separator),
            'Development tools': plan.tools.join(separator),
            'Required skills': plan.skills.join(separator),
          }),
        ]),
        section('Bill of Materials', Icons.memory, [
          if (parts.isEmpty)
            const EngiText('No hardware components required.')
          else ...[
            const EngiText(
              'Check specifications and electrical compatibility. Catalog inventory is unconfirmed. Prices and stock can change.',
            ),
            for (final part in parts) ...[
              const Divider(height: 26),
              line(part),
            ],
          ],
        ], expanded: true),
        section('Component cost summary', Icons.calculate_outlined, [
          if (parts.isEmpty)
            const EngiText(
              'No component estimate applies to this software plan.',
            )
          else ...[
            EngiText(
              !cost.complete
                  ? 'Partial estimate'
                  : provisional
                  ? 'Provisional estimate'
                  : 'All essential parts priced',
              style: style.titleMedium,
            ),
            if (provisional)
              const EngiText(
                'Includes selected possible matches. Technical suitability is unconfirmed.',
              ),
            if (onToggle == null) const LinearProgressIndicator(),
            metric(
              provisional
                  ? 'Provisional essential subtotal'
                  : 'Known essential subtotal',
              cost.subtotal == null
                  ? tr('Price unknown')
                  : money(cost.subtotal!),
            ),
            if (cost.budget != null) metric('Budget', money(cost.budget!)),
            if (cost.remaining != null)
              metric(
                provisional
                    ? 'Budget after provisional costs'
                    : 'Budget after known costs',
                money(cost.remaining!),
              ),
            if (cost.fits != null)
              EngiText(
                cost.fits!
                    ? 'Priced essential parts fit the budget.'
                    : 'Essential parts exceed the budget.',
              ),
            if (cost.unresolved.isNotEmpty) ...[
              label('Unresolved essential parts'),
              prose(cost.unresolved.join(separator)),
            ],
            const Divider(height: 24),
            const EngiText(
              'Possible matches count only when selected. Optional parts and other project expenses are excluded.',
            ),
          ],
        ], expanded: true),
        section('Testing and acceptance criteria', Icons.fact_check_outlined, [
          pairs(plan.tests),
        ]),
        section('Risks and mitigations', Icons.shield_outlined, [
          pairs(plan.risks),
        ]),
        if (plan.sources.isNotEmpty)
          section('Verified EngiBridge references', Icons.link, [
            for (final item in plan.sources) source(item),
          ], expanded: true),
      ],
    );
  }
}
