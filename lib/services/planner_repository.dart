import '../models/ai_project_input.dart';
import '../models/planner_result.dart';
import 'auth_session.dart';

class PlannerRepository {
  const PlannerRepository(this.session);
  final AuthSession session;

  Future<PlanEstimate> reprice(
    AiProjectInput input,
    List<PlanPart> parts,
    PlanPart toggle,
  ) async {
    final json = await session.authorizedRequest(
      'POST',
      '/ai/planner/estimate',
      body: {
        'budgetNis': input.budget,
        'components': [
          for (final p in parts)
            p.selection(p == toggle ? !p.provisional : p.provisional),
        ],
      },
    );
    final next = PlanEstimate.fromJson(json, input);
    if (next.parts.length != parts.length) throw const FormatException();
    for (final (i, line) in next.parts.indexed) {
      final old = parts[i];
      if (line.type != old.type ||
          line.quantity != old.quantity ||
          line.essential != old.essential ||
          (line.product != null &&
              (line.product!.id != old.product?.id ||
                  line.product!.kind != old.product?.kind ||
                  line.product!.name != old.product?.name)) ||
          (line.provisional &&
              !(old == toggle ? !old.provisional : old.provisional))) {
        throw const FormatException();
      }
    }
    return next;
  }

  Future<PlannerResult> plan(AiProjectInput input) async {
    final json = await session.authorizedRequest(
      'POST',
      '/ai/planner',
      body: {
        'title': input.title,
        'description': input.description,
        'major': input.major,
        'experienceLevel': input.experience,
        if (input.skills.isNotEmpty) 'skills': input.skills,
        'budgetNis': ?input.budget,
        'durationWeeks': input.weeks,
        'teamSize': input.teamSize,
        if (input.constraints.isNotEmpty) 'constraints': input.constraints,
        'language': input.language,
      },
    );
    return PlannerResult.fromJson(json, input);
  }
}
