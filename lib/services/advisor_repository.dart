import '../models/advisor_result.dart';
import 'auth_session.dart';

class AdvisorRepository {
  const AdvisorRepository(this.session);
  final AuthSession session;

  Future<AdvisorResult> advise({
    required String major,
    required List<String> interests,
    required String experience,
    required List<String> skills,
    required num? budget,
    required int weeks,
    required int teamSize,
    required String constraints,
    required String language,
  }) async {
    final json = await session.authorizedRequest(
      'POST',
      '/ai/advisor',
      body: {
        'major': major,
        'interests': interests,
        'experienceLevel': experience,
        if (skills.isNotEmpty) 'skills': skills,
        'budgetNis': ?budget,
        'durationWeeks': weeks,
        'teamSize': teamSize,
        if (constraints.isNotEmpty) 'constraints': constraints,
        'language': language,
      },
    );
    return AdvisorResult.fromJson(json, language, weeks);
  }
}
