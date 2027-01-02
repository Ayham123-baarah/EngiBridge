const advisorLevels = ['BEGINNER', 'INTERMEDIATE', 'ADVANCED'];

enum Grounding { verified, contextOnly, noMatches }

Never _invalid() => throw const FormatException('Invalid Advisor response');

String _text(dynamic value) =>
    value is String && value.trim().isNotEmpty ? value : _invalid();

Map<String, dynamic> _object(dynamic value) =>
    value is Map<String, dynamic> ? value : _invalid();

List<T> _items<T>(dynamic value, int min, int max, T Function(dynamic) parse) {
  if (value is! List || value.length < min || value.length > max) _invalid();
  return value.map(parse).toList(growable: false);
}

class AdvisorResult {
  final String language;
  final Grounding grounding;
  final List<ProjectIdea> ideas;

  AdvisorResult.fromJson(
    Map<String, dynamic> json,
    String expectedLanguage,
    int weeks,
  ) : language = _text(json['language']),
      grounding = switch (json['groundingStatus']) {
        'VERIFIED_REFERENCES' => Grounding.verified,
        'CONTEXT_ONLY' => Grounding.contextOnly,
        'NO_MATCHES' => Grounding.noMatches,
        _ => _invalid(),
      },
      ideas = _items(
        json['ideas'],
        0,
        3,
        (item) => ProjectIdea._(_object(item), weeks),
      ) {
    final cited = ideas.any((idea) => idea.sources.isNotEmpty);
    if (language != expectedLanguage ||
        (ideas.isNotEmpty && ideas.length != 3) ||
        json['grounded'] != cited ||
        cited != (grounding == Grounding.verified)) {
      _invalid();
    }
  }
}

class ProjectIdea {
  final String title, summary, fit, difficulty;
  final int estimatedWeeks;
  final List<String> requiredSkills, componentTypes, challenges, risks;
  final List<AdvisorSource> sources;

  ProjectIdea._(Map<String, dynamic> json, int weeks)
    : title = _text(json['title']),
      summary = _text(json['summary']),
      fit = _text(json['fit']),
      difficulty = _text(json['difficulty']),
      estimatedWeeks = json['estimatedWeeks'] is int
          ? json['estimatedWeeks']
          : _invalid(),
      requiredSkills = _items(json['requiredSkills'], 1, 3, _text),
      componentTypes = _items(json['componentTypes'], 0, 6, _text),
      challenges = _items(json['challenges'], 1, 3, _text),
      risks = _items(json['risks'], 1, 3, _text),
      sources = _items(
        json['sources'],
        0,
        3,
        (item) => AdvisorSource.fromJson(_object(item)),
      ) {
    if (!advisorLevels.contains(difficulty) ||
        estimatedWeeks < 1 ||
        estimatedWeeks > weeks) {
      _invalid();
    }
  }
}

class AdvisorSource {
  final String kind, id, name;
  final String? priceNis;
  final int? quantity;

  AdvisorSource.fromJson(Map<String, dynamic> json)
    : kind = _text(json['kind']),
      id = _text(json['id']),
      name = _text(json['name']),
      priceNis = json['priceNis'] == null ? null : _text(json['priceNis']),
      quantity = switch (json['quantityAvailable']) {
        null => null,
        int n when n > 0 => n,
        _ => _invalid(),
      } {
    // Catalog keys are opaque strings. Only listing and project IDs use UUIDs.
    if (id.length > 120 ||
        (kind == 'CATALOG' && id.startsWith('listing:')) ||
        (kind != 'CATALOG' && !RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(id)) ||
        (priceNis != null && !RegExp(r'^\d+\.\d{2}$').hasMatch(priceNis!))) {
      _invalid();
    }
    final valid = switch (kind) {
      'PROJECT' => priceNis == null && quantity == null,
      'CATALOG' => json.containsKey('priceNis') && quantity == null,
      'MARKETPLACE' => priceNis != null && quantity != null,
      _ => false,
    };
    if (!valid) _invalid();
  }
}
