import 'advisor_result.dart';

class AiProjectInput {
  const AiProjectInput({
    required this.major,
    required this.experience,
    required this.skills,
    required this.budget,
    required this.weeks,
    required this.teamSize,
    required this.constraints,
    required this.language,
    this.title = '',
    this.description = '',
    this.interests = const [],
  });
  final String title, description, major, experience, constraints, language;
  final List<String> interests, skills;
  final int weeks, teamSize;
  final num? budget;

  AiProjectInput forIdea(ProjectIdea idea) => AiProjectInput(
    title: idea.title,
    description: idea.summary,
    major: major,
    experience: experience,
    skills: skills,
    budget: budget,
    weeks: weeks,
    teamSize: teamSize,
    constraints: constraints,
    language: language,
  );
}
