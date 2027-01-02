import 'advisor_result.dart';
import 'ai_project_input.dart';

Never _invalid() => throw const FormatException('Invalid project plan');
typedef _Json = Map<String, dynamic>;
_Json _object(dynamic value) => value is _Json ? value : _invalid();
String _text(dynamic value) =>
    value is String && value.trim().isNotEmpty ? value : _invalid();
int _int(dynamic value, int max) =>
    value is int && value >= 1 && value <= max ? value : _invalid();
List<T> _list<T>(dynamic value, int min, int max, T Function(dynamic) parse) {
  if (value is! List || value.length < min || value.length > max) _invalid();
  return value.map(parse).toList(growable: false);
}

String? _amount(dynamic value, {bool signed = false}) {
  if (value == null) return null;
  final s = _text(value);
  if (!RegExp(r'^-?\d+\.\d{2}$').hasMatch(s) || !signed && s.startsWith('-')) {
    _invalid();
  }
  return s;
}

class PlanPart {
  final String type, purpose, specification, status;
  final int quantity;
  final bool essential;
  final String? subtotal, reason;
  final int? packSize, purchaseUnits;
  bool get provisional => status == 'POSSIBLE' && subtotal != null;
  final AdvisorSource? product;
  PlanPart(Map<String, dynamic> j)
    : type = _text(j['type']),
      purpose = _text(j['purpose']),
      specification = _text(j['specification']),
      quantity = _int(j['quantity'], 100),
      essential = j['essential'] is bool ? j['essential'] : _invalid(),
      status = _text(j['status']),
      packSize = j['packSize'] == null ? null : _int(j['packSize'], 10000),
      purchaseUnits = j['purchaseUnits'] == null
          ? null
          : _int(j['purchaseUnits'], 100),
      reason = j['reason'] == null ? null : _text(j['reason']),
      product = j['product'] == null
          ? null
          : AdvisorSource.fromJson(_object(j['product'])),
      subtotal = _amount(j['subtotalNis']) {
    final source = product;
    if (!const ['EXACT', 'POSSIBLE', 'NONE'].contains(status) ||
        (status == 'NONE') != (source == null) ||
        source?.kind == 'PROJECT') {
      _invalid();
    }
    if ((packSize == null) != (purchaseUnits == null) ||
        (source == null && packSize != null) ||
        (packSize != null && purchaseUnits != (quantity / packSize!).ceil())) {
      _invalid();
    }
    final expected = source == null
        ? 'MISSING'
        : packSize == null
        ? 'UNKNOWN_PACK'
        : (source.quantity ?? purchaseUnits!) < purchaseUnits!
        ? 'INSUFFICIENT_STOCK'
        : source.priceNis == null
        ? 'UNPRICED'
        : status == 'POSSIBLE' && subtotal == null
        ? 'VERIFY_SPECS'
        : null;
    if (reason != expected || (subtotal == null) != (reason != null)) {
      _invalid();
    }
  }

  Map<String, dynamic> selection(bool include) => {
    'type': type,
    'purpose': purpose,
    'specification': specification,
    'essential': essential,
    'quantity': quantity,
    'product': product == null
        ? null
        : {
            'id': product!.id,
            'name': product!.name,
            'kind': product!.kind,
            'include': include,
          },
  };
}

class PlanCost {
  final String? subtotal, budget, remaining;
  final bool complete;
  final bool? fits;
  final List<String> unresolved;
  PlanCost(Map<String, dynamic> j, List<PlanPart> parts, AiProjectInput input)
    : subtotal = _amount(j['subtotalNis']),
      budget = _amount(j['budgetNis']),
      remaining = _amount(j['remainingNis'], signed: true),
      complete = j['complete'] is bool ? j['complete'] : _invalid(),
      fits = j['fitsBudget'] == null || j['fitsBudget'] is bool
          ? j['fitsBudget']
          : _invalid(),
      unresolved = _list(j['unresolved'], 0, 8, _text) {
    final needed = parts.where((p) => p.essential);
    final unknown = needed
        .where((p) => p.subtotal == null)
        .map((p) => p.type)
        .toSet();
    if (unknown.length != unresolved.length ||
        !unresolved.toSet().containsAll(unknown) ||
        complete != (needed.isNotEmpty && unknown.isEmpty) ||
        (subtotal != null) != needed.any((p) => p.subtotal != null) ||
        budget != input.budget?.toStringAsFixed(2) ||
        (remaining != null) != (budget != null && subtotal != null) ||
        (fits != null) !=
            (complete && budget != null && !needed.any((p) => p.provisional)) ||
        (fits != null && fits == remaining!.startsWith('-'))) {
      _invalid();
    }
  }
}

class Milestone {
  final int start, end;
  final String phase, objective, deliverable;
  final List<String> tasks;
  Milestone(Map<String, dynamic> j, int weeks)
    : start = _int(j['startWeek'], weeks),
      end = _int(j['endWeek'], weeks),
      phase = _text(j['phase']),
      objective = _text(j['objective']),
      deliverable = _text(j['deliverable']),
      tasks = _list(j['tasks'], 1, 3, _text);
}

typedef PlanPair = (String, String);
List<PlanPair> _pairs(dynamic data, String a, String b, {int? count}) => _list(
  data,
  count ?? 1,
  count ?? 4,
  (v) => (_text(_object(v)[a]), _text(_object(v)[b])),
);

class PlanEstimate {
  final List<PlanPart> parts;
  late final PlanCost cost;
  PlanEstimate.fromJson(Map<String, dynamic> j, AiProjectInput input)
    : parts = _list(j['components'], 0, 8, (v) => PlanPart(_object(v))) {
    cost = PlanCost(_object(j['cost']), parts, input);
  }
}

class PlannerResult {
  final String title,
      language,
      objective,
      deliverable,
      approach,
      difficulty,
      mode;
  final int weeks;
  final List<Milestone> timeline;
  final List<PlanPair> team, tests, risks;
  final List<String> software, tools, skills;
  final PlanEstimate estimate;
  final List<AdvisorSource> sources;

  PlannerResult.fromJson(Map<String, dynamic> j, AiProjectInput input)
    : title = _text(j['title']),
      language = _text(j['language']),
      objective = _text(j['objective']),
      deliverable = _text(j['deliverable']),
      approach = _text(j['approach']),
      mode = _text(j['mode']),
      difficulty = _text(j['difficulty']),
      weeks = _int(j['estimatedWeeks'], 52),
      timeline = _list(
        j['timeline'],
        input.weeks == 1 ? 1 : 2,
        8,
        (v) => Milestone(_object(v), input.weeks),
      ),
      team = _pairs(j['team'], 'role', 'responsibility', count: input.teamSize),
      tests = _pairs(j['tests'], 'procedure', 'acceptance'),
      risks = _pairs(j['risks'], 'risk', 'mitigation'),
      software = _list(j['software'], 0, 5, _text),
      tools = _list(j['tools'], 1, 5, _text),
      skills = _list(j['skills'], 1, 5, _text),
      estimate = PlanEstimate.fromJson(j, input),
      sources = _list(
        j['sources'],
        0,
        3,
        (v) => AdvisorSource.fromJson(_object(v)),
      ) {
    final parts = estimate.parts;
    if (parts.any((p) => p.provisional) ||
        title != input.title ||
        language != input.language ||
        weeks != input.weeks ||
        !advisorLevels.contains(difficulty) ||
        !const ['SOFTWARE', 'HARDWARE', 'MIXED'].contains(mode) ||
        (mode == 'HARDWARE') != software.isEmpty ||
        (mode == 'SOFTWARE'
            ? parts.isNotEmpty
            : !parts.any((p) => p.essential))) {
      _invalid();
    }
    int next = 1;
    for (final step in timeline) {
      if (step.start != next || step.end < step.start) _invalid();
      next = step.end + 1;
    }
    if (next != weeks + 1) _invalid();
  }
}
