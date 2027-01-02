import 'package:flutter/material.dart';

import '../l10n/engi_localization.dart';
import '../models/advisor_result.dart';
import '../models/ai_project_input.dart';
import 'advisor_results.dart';

class AiProjectForm extends StatefulWidget {
  const AiProjectForm({
    super.key,
    required this.onSubmit,
    this.initial,
    this.error,
    this.planner = false,
  });
  final AiProjectInput? initial;
  final bool planner;
  final String? error;
  final ValueChanged<AiProjectInput> onSubmit;
  @override
  State<AiProjectForm> createState() => _AiProjectFormState();
}

class _AiProjectFormState extends State<AiProjectForm> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _form = GlobalKey<FormState>();
  final _major = TextEditingController();
  final _interests = TextEditingController();
  final _skills = TextEditingController();
  final _weeks = TextEditingController(text: '6');
  final _team = TextEditingController(text: '2');
  final _budget = TextEditingController();
  final _constraints = TextEditingController();
  String _experience = advisorLevels.first;

  String? _language;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial == null) return;
    _title.text = initial.title;
    _description.text = initial.description;
    _major.text = initial.major;
    _interests.text = initial.interests.join(', ');
    _skills.text = initial.skills.join(', ');
    _budget.text = initial.budget?.toString() ?? '';
    _weeks.text = initial.weeks.toString();
    _team.text = initial.teamSize.toString();
    _constraints.text = initial.constraints;
    _experience = initial.experience;
    _language = initial.language;
  }

  @override
  void dispose() {
    for (final field in [
      _title,
      _description,
      _major,
      _interests,
      _skills,
      _weeks,
      _team,
      _budget,
      _constraints,
    ]) {
      field.dispose();
    }
    super.dispose();
  }

  String get _locale => _language ?? (context.isArabic ? 'ar' : 'en');

  static final _letters = RegExp(r'\p{L}', unicode: true);
  List<String> _list(String input) => input
      .split(RegExp('[,،\\n]'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  String _number(String input) => input
      .trim()
      .replaceAll('٫', '.')
      .replaceAllMapped(
        RegExp('[٠-٩۰-۹]'),
        (m) => (m[0]!.codeUnitAt(0) & 15).toString(),
      );

  String? _validateList(String text, int max, {bool optional = false}) {
    final items = _list(text);
    if (items.isEmpty && (!optional || text.trim().isNotEmpty)) {
      return context.tr('Enter at least one interest or skill.');
    }
    if (items.length > max) {
      return context.tr(
        max == 6 ? 'Use up to 6 interests.' : 'Use up to 10 skills.',
      );
    }
    if (items.toSet().length != items.length ||
        items.any((s) => s.length > 60 || !_letters.hasMatch(s))) {
      return context.tr(
        'Use distinct entries with letters, up to 60 characters each.',
      );
    }
    return null;
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    widget.onSubmit(
      AiProjectInput(
        title: _title.text.trim(),
        description: _description.text.trim(),
        major: _major.text.trim(),
        interests: _list(_interests.text),
        experience: _experience,
        skills: _list(_skills.text),
        budget: num.tryParse(_number(_budget.text)),
        weeks: int.parse(_number(_weeks.text)),
        teamSize: int.parse(_number(_team.text)),
        constraints: _constraints.text.trim(),
        language: _locale,
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    required int limit,
    String? hint,
    int lines = 1,
    TextInputType? keyboard,
    String? Function(String)? check,
  }) {
    return TextFormField(
      key: ValueKey(label),
      controller: controller,
      keyboardType: keyboard,
      maxLines: lines,
      maxLength: limit,
      validator: (s) => check?.call(s ?? ''),
      decoration: InputDecoration(
        labelText: context.tr(label),
        counterText: '',
        helperText: hint == null ? null : context.tr(hint),
        helperMaxLines: 3,
        errorMaxLines: 4,
      ),
    );
  }

  Widget _integer(TextEditingController controller, String label, int max) =>
      _field(
        controller,
        label,
        limit: 2,
        keyboard: TextInputType.number,
        check: (s) {
          final value = int.tryParse(_number(s));
          return value != null && value >= 1 && value <= max
              ? null
              : context.tr(
                  max == 52 ? 'Enter 1 to 52 weeks.' : 'Enter 1 to 10 people.',
                );
        },
      );

  Widget _choice(
    String label,
    String value,
    Map<String, String> items,
    ValueChanged<String> change,
  ) => DropdownButtonFormField<String>(
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: context.tr(label)),
    items: [
      for (final item in items.entries)
        DropdownMenuItem(value: item.key, child: EngiText(item.value)),
    ],
    onChanged: (value) {
      if (value != null) setState(() => change(value));
    },
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final planner = widget.planner;
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                planner ? Icons.assignment_outlined : Icons.lightbulb_outline,
                color: theme.colorScheme.secondary,
                size: 30,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: EngiText(
                  planner ? 'AI Project Planner' : 'AI Project Advisor',
                  style: theme.textTheme.headlineSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          EngiText(
            planner
                ? 'Plan your engineering project, organize tasks, and generate a Bill of Materials (BOM).'
                : 'Get three project ideas tailored to your interests, time and budget.',
          ),
          if (widget.error != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Semantics(
                liveRegion: true,
                child: EngiText(
                  widget.error!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            ),
          const SizedBox(height: 16),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (planner) ...[
                    _field(
                      _title,
                      'Project title',
                      limit: 120,
                      check: (s) =>
                          _letters.hasMatch(s) && s.trim().length <= 120
                          ? null
                          : context.tr('Enter a project title.'),
                    ),
                    const SizedBox(height: 16),
                    _field(
                      _description,
                      'Project description',
                      limit: 1200,
                      lines: 4,
                      check: (s) =>
                          _letters.hasMatch(s) && s.trim().length <= 1200
                          ? null
                          : context.tr('Describe what you want to build.'),
                    ),
                    const Divider(height: 36),
                  ],
                  EngiText(
                    'Your background',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  _pairs([
                    _field(
                      _major,
                      'Engineering major',
                      limit: 100,
                      check: (s) =>
                          _letters.hasMatch(s) && s.trim().length <= 100
                          ? null
                          : context.tr('Enter your engineering major.'),
                    ),
                    _choice(
                      'Experience level',
                      _experience,
                      levelLabels,
                      (s) => _experience = s,
                    ),
                    if (!planner)
                      _field(
                        _interests,
                        'Areas of interest',
                        limit: 370,
                        hint: 'Up to 6, separated by commas',
                        check: (s) => _validateList(s, 6),
                      ),
                    _field(
                      _skills,
                      'Skills (optional)',
                      limit: 620,
                      hint: 'Up to 10, separated by commas',
                      check: (s) => _validateList(s, 10, optional: true),
                    ),
                  ]),
                  const Divider(height: 36),
                  EngiText(
                    'Project preferences',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  _pairs([
                    _integer(_weeks, 'Duration in weeks', 52),
                    _integer(_team, 'Team size', 10),
                    _field(
                      _budget,
                      'Budget in NIS (optional)',
                      limit: 10,
                      keyboard: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      check: (s) {
                        final n = _number(s);
                        if (n.isEmpty ||
                            RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(n) &&
                                num.parse(n) <= 100000) {
                          return null;
                        }
                        return context.tr(
                          'Enter 0 to 100000 with up to two decimal places.',
                        );
                      },
                    ),
                    _choice('Answer language', _locale, {
                      'en': 'English',
                      'ar': 'Arabic',
                    }, (s) => _language = s),
                  ]),
                  const SizedBox(height: 16),
                  _field(
                    _constraints,
                    'Other constraints (optional)',
                    limit: 500,
                    lines: 2,
                    check: (s) => s.trim().length <= 500
                        ? null
                        : context.tr('Use up to 500 characters.'),
                  ),
                  const SizedBox(height: 12),
                  EngiText(
                    'Preferences are sent to the AI provider. Leave out personal details.',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _submit,
            icon: const Icon(Icons.auto_awesome_outlined),
            label: EngiText(
              planner ? 'Generate project plan' : 'Suggest projects',
            ),
          ),
        ],
      ),
    );
  }

  Widget _pairs(List<Widget> fields) => LayoutBuilder(
    builder: (context, box) {
      final width = box.maxWidth >= 620
          ? (box.maxWidth - 16) / 2
          : box.maxWidth;
      return Wrap(
        spacing: 16,
        runSpacing: 18,
        children: [
          for (final field in fields) SizedBox(width: width, child: field),
        ],
      );
    },
  );
}
