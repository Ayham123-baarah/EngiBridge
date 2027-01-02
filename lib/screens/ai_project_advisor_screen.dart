import 'package:flutter/material.dart';

import '../design_system/widgets/engi_page_scroll.dart';
import '../l10n/engi_localization.dart';
import '../models/advisor_result.dart';
import '../services/advisor_repository.dart';
import '../services/auth_session.dart';
import '../models/ai_project_input.dart';
import '../services/planner_repository.dart';
import 'ai_project_form.dart';
import 'project_planner_screen.dart';
import 'advisor_results.dart';

class AiProjectAdvisorScreen extends StatefulWidget {
  const AiProjectAdvisorScreen({super.key, this.repository, this.onOpenSource});
  final AdvisorRepository? repository;
  final Future<void> Function(AdvisorSource)? onOpenSource;

  @override
  State<AiProjectAdvisorScreen> createState() => _AdvisorState();
}

class _AdvisorState extends State<AiProjectAdvisorScreen> {
  AiProjectInput? _input, _draft;
  String? _error;
  bool _loading = false;
  AdvisorResult? _result;

  Future<void> _submit(AiProjectInput input) async {
    if (_loading) return;
    _input = input;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await (widget.repository ?? AdvisorRepository(authSession))
          .advise(
            major: input.major,
            interests: input.interests,
            experience: input.experience,
            skills: input.skills,
            budget: input.budget,
            weeks: input.weeks,
            teamSize: input.teamSize,
            constraints: input.constraints,
            language: input.language,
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

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    if (draft != null) {
      return ProjectPlannerScreen(
        initial: draft,
        repository: PlannerRepository(
          widget.repository?.session ?? authSession,
        ),
        onOpenSource: widget.onOpenSource,
        onBackToIdeas: () => setState(() => _draft = null),
      );
    }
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
              onPlan: (idea) => setState(() => _draft = _input!.forIdea(idea)),
              onOpenSource: widget.onOpenSource,
              onEdit: () => setState(() => _result = null),
            )
          : AiProjectForm(initial: _input, error: _error, onSubmit: _submit),
    );
  }
}
