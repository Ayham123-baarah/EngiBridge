import 'package:flutter/material.dart';

import '../design_system/widgets/engi_page_scroll.dart';
import '../l10n/engi_localization.dart';
import '../models/advisor_result.dart';
import '../models/ai_project_input.dart';
import '../models/planner_result.dart';
import '../services/auth_session.dart';
import '../services/planner_repository.dart';
import 'ai_project_form.dart';
import 'planner_results.dart';

class ProjectPlannerScreen extends StatefulWidget {
  const ProjectPlannerScreen({
    super.key,
    this.initial,
    this.repository,
    this.onOpenSource,
    this.onBackToIdeas,
  });
  final AiProjectInput? initial;
  final PlannerRepository? repository;
  final Future<void> Function(AdvisorSource)? onOpenSource;
  final VoidCallback? onBackToIdeas;
  @override
  State<ProjectPlannerScreen> createState() => _PlannerState();
}

class _PlannerState extends State<ProjectPlannerScreen> {
  late AiProjectInput? _input = widget.initial;
  bool _loading = false;
  String? _error;
  PlannerResult? _result;
  PlanEstimate? _estimate;
  bool _updating = false;

  Future<void> _toggle(PlanPart part) async {
    if (_updating) return;
    setState(() => _updating = true);
    try {
      final next = await (widget.repository ?? PlannerRepository(authSession))
          .reprice(_input!, _estimate!.parts, part);
      if (mounted) setState(() => _estimate = next);
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: EngiText(
              'Estimate update failed. Check the selected records and try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  Future<void> _submit(AiProjectInput input) async {
    if (_loading) return;
    setState(() {
      _input = input;
      _loading = true;
      _error = null;
    });
    try {
      _result = await (widget.repository ?? PlannerRepository(authSession))
          .plan(input);
      _estimate = _result!.estimate;
    } on AuthApiException catch (e) {
      _error = switch ((e.statusCode, e.code)) {
        (401, _) ||
        (403, _) => 'Sign in with a verified account to use the Planner.',
        (400, _) => 'Check your preferences and try again.',
        (429, 'AI_DAILY_LIMIT_REACHED') =>
          'Daily AI limit reached. Try again tomorrow.',
        (429, _) => 'Too many requests. Wait before trying again.',
        (504, _) ||
        (_, 'AI_TIMEOUT') => 'The Planner timed out. Please try again later.',
        (502, _) => 'Incomplete project plan. Please try again later.',
        (_, 'AI_DISABLED') => 'The Planner is disabled on this server.',
        (_, 'AI_RETRIEVAL_UNAVAILABLE') =>
          'Planner sources are temporarily unavailable.',
        _ => 'Planner unavailable. Check your connection or try again later.',
      };
    } on FormatException {
      _error = 'Incomplete project plan. Please try again later.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return EngiPageScroll(
      key: ValueKey((_loading, result != null)),
      maxWidth: 900,
      centerVertically: _loading,
      showBackToTop: result != null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.onBackToIdeas != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: widget.onBackToIdeas,
                icon: const Icon(Icons.arrow_back),
                label: const EngiText('Back to project ideas'),
              ),
            ),
          if (_loading)
            Semantics(
              liveRegion: true,
              child: const Column(
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 20),
                  EngiText(
                    'Preparing your schedule and checking component prices…',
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
          else if (result != null)
            PlannerResults(
              plan: result,
              estimate: _estimate!,
              onToggle: _updating ? null : _toggle,
              onOpenSource: widget.onOpenSource,
              onEdit: () => setState(() => _result = null),
            )
          else
            AiProjectForm(
              planner: true,
              initial: _input,
              error: _error,
              onSubmit: _submit,
            ),
        ],
      ),
    );
  }
}
