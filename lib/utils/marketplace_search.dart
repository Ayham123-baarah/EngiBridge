/// Lightweight local matching; never changes the actual catalog records.
String normalizeMarketplaceSearch(String value) => value.toLowerCase()
    .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ').trim();

List<String> marketplaceSearchWords(String value) =>
    normalizeMarketplaceSearch(value).split(' ').where((s) => s.isNotEmpty).toList();

bool _oneEdit(String a, String b) {
  if ((a.length - b.length).abs() > 1) return false;
  if (a.length == b.length) {
    final differences = <int>[];
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) differences.add(i);
      if (differences.length > 2) return false;
    }
    return differences.length <= 1 || (differences.length == 2 &&
      differences[1] == differences[0] + 1 &&
      a[differences[0]] == b[differences[1]] &&
      a[differences[1]] == b[differences[0]]);
  }
  final shorter = a.length < b.length ? a : b;
  final longer = a.length < b.length ? b : a;
  var i = 0;
  while (i < shorter.length && shorter[i] == longer[i]) {
    i++;
  }
  return shorter.substring(i) == longer.substring(i + 1);
}

bool marketplaceSearchMatches(String haystack, List<String> terms, {bool fuzzy = true}) {
  final normalized = normalizeMarketplaceSearch(haystack);
  final words = fuzzy ? marketplaceSearchWords(normalized) : const <String>[];
  final letters = RegExp(r'^[a-z]+$');
  return terms.every((term) => normalized.contains(term) ||
    (fuzzy && term.length >= 5 && letters.hasMatch(term) &&
      words.any((word) => word.length >= 4 && letters.hasMatch(word) && _oneEdit(term, word))));
}

/// Name suggestions are deduplicated and ranked exact, prefix, substring, typo.
List<String> marketplaceSuggestions(Iterable<String> names, String query, {int limit = 6}) {
  final normalized = normalizeMarketplaceSearch(query);
  if (normalized.isEmpty) return const [];
  final terms = marketplaceSearchWords(normalized);
  final ranked = <(String, int)>[];
  final seen = <String>{};
  for (final name in names) {
    final key = normalizeMarketplaceSearch(name);
    if (key.isEmpty || !seen.add(key)) continue;
    final score = key == normalized ? 0 : key.startsWith(normalized) ? 1
      : marketplaceSearchMatches(key, terms, fuzzy: false) ? 2
      : marketplaceSearchMatches(key, terms) ? 3 : 4;
    if (score < 4) ranked.add((name, score));
  }
  ranked.sort((a, b) {
    final score = a.$2.compareTo(b.$2);
    return score == 0 ? a.$1.toLowerCase().compareTo(b.$1.toLowerCase()) : score;
  });
  return ranked.take(limit).map((entry) => entry.$1).toList();
}
