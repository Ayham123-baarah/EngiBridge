import 'package:flutter/material.dart';

import '../design_system/widgets/engi_page_scroll.dart';
import '../l10n/engi_localization.dart';
import '../models/advisor_result.dart';
import '../services/advisor_repository.dart';
import '../services/auth_session.dart';
import 'advisor_results.dart';

class AiProjectAdvisorScreen extends StatefulWidget {
  const AiProjectAdvisorScreen({super.key, this.repository, this.onOpenSource});
  final AdvisorRepository? repository;
  final Future<void> Function(AdvisorSource)? onOpenSource;

  @override
  State<AiProjectAdvisorScreen> createState() => _AdvisorState();
}

class _AdvisorState extends State<AiProjectAdvisorScreen> {
  final _form = GlobalKey<FormState>();
  final _major = TextEditingController();
  final _interests = TextEditingController();
  final _skills = TextEditingController();
  final _weeks = TextEditingController(text: '6');
  final _team = TextEditingController(text: '2');
  final _budget = TextEditingController();
  final _constraints = TextEditingController();
  String _experience = advisorLevels.first;
  String? _language, _error;
  bool _loading = false;
  AdvisorResult? _result;

  @override
  void dispose() {
    for (final field in [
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

  Future<void> _submit() async {
    if (_loading || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await (widget.repository ?? AdvisorRepository(authSession))
          .advise(
            major: _major.text.trim(),
            interests: _list(_interests.text),
            experience: _experience,
            skills: _list(_skills.text),
            budget: num.tryParse(_number(_budget.text)),
            weeks: int.parse(_number(_weeks.text)),
            teamSize: int.parse(_number(_team.text)),
            constraints: _constraints.text.trim(),
            language: _locale,
          );
      if (result.ideas.isEmpty) {
        _error = 'No ideas returned. Adjust your preferences and try again.';
      } else {
        _result = result;
      }
    } on AuthApiException catch (e) {
      _error = switch ((e.statusCode, e.code)) {
        (504, _) ||
        (_, 'AI_TIMEOUT') => 'The Advisor timed out. Please try again later.',
        (401, _) ||
        (403, _) => 'Sign in with a verified account to use the Advisor.',
        (400, _) => 'Check your preferences and try again.',
        (429, 'AI_DAILY_LIMIT_REACHED') =>
          'Daily Advisor limit reached. Try again tomorrow.',
        (429, _) => 'Too many requests. Wait before trying again.',
        (502, _) => 'Incomplete recommendations. Please try again later.',
        (_, 'AI_DISABLED') => 'The Advisor is disabled on this server.',
        (_, 'AI_RETRIEVAL_UNAVAILABLE') =>
          'Advisor sources are temporarily unavailable.',
        _ => 'Advisor unavailable. Check your connection or try again later.',
      };
    } on FormatException {
      _error = 'Incomplete recommendations. Please try again later.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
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
    final result = _result;
    return EngiPageScroll(
      key: ValueKey((_loading, result != null)),
      maxWidth: 900,
      centerVertically: _loading,
      child: _loading
          ? Semantics(
              liveRegion: true,
              child: const Column(
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 20),
                  EngiText(
                    'Preparing three ideas and checking references…',
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 8),
                  EngiText(
                    'This can take about two minutes.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          : result != null
          ? AdvisorResults(
              result: result,
              onOpenSource: widget.onOpenSource,
              onEdit: () => setState(() => _result = null),
            )
          : Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.lightbulb_outline,
                        color: theme.colorScheme.secondary,
                        size: 30,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: EngiText(
                          'AI Project Advisor',
                          style: theme.textTheme.headlineSmall,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const EngiText(
                    'Get three project ideas tailored to your interests, time and budget.',
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Semantics(
                        liveRegion: true,
                        child: EngiText(
                          _error!,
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
                              check: (s) =>
                                  _validateList(s, 10, optional: true),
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
                    label: const EngiText('Suggest projects'),
                  ),
                ],
              ),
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
