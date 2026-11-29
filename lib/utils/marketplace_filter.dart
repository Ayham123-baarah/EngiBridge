import 'marketplace_sort.dart';
import 'marketplace_search.dart';

enum MarketplaceSource { all, students, suppliers }
enum MarketplaceCondition { any, newItem, used }

/// Filters the existing approved feed and catalog. Supplier condition is unknown,
/// not implicitly new. Price bounds are inclusive; missing prices cannot match.
List<Map<String, dynamic>> filterMarketplace(
  Iterable<Map<String, dynamic>> products, {
  String query = '',
  MarketplaceSource source = MarketplaceSource.all,
  MarketplaceCondition condition = MarketplaceCondition.any,
  bool featuredOnly = false,
  String? supplier,
  int? categoryId,
  int? subcategoryId,
  double? minPrice,
  double? maxPrice,
  MarketplaceSort sort = MarketplaceSort.newest,
  required String Function(int) categoryName,
  required String Function(int) subcategoryName,
}) {
  int id(Object? value) => int.tryParse('$value') ?? -1;
  final terms = marketplaceSearchWords(query);
  final matches = products.where((p) {
    final student = p['is_student_listing'] == true;
    if (source == MarketplaceSource.students && !student) return false;
    if (source == MarketplaceSource.suppliers && student) return false;
    if (featuredOnly && p['featured'] != true) return false;
    if (supplier != null && (student || p['supplier_name']?.toString().trim() != supplier)) return false;
    if (categoryId != null && id(p['category_id']) != categoryId) return false;
    if (subcategoryId != null && id(p['subcategory_id']) != subcategoryId) return false;
    if (condition != MarketplaceCondition.any) {
      if (!student) return false;
      final expected = condition == MarketplaceCondition.newItem ? 'new' : 'used';
      if (p['item_condition']?.toString().toLowerCase() != expected) return false;
    }
    if (minPrice != null || maxPrice != null) {
      final price = double.tryParse('${p['price_nis']}');
      if (price == null || !price.isFinite || price < 0) return false;
      if (minPrice != null && price < minPrice) return false;
      if (maxPrice != null && price > maxPrice) return false;
    }
    final haystack = [
      p['name'], p['supplier_name'], p['description'],
      categoryName(id(p['category_id'])), subcategoryName(id(p['subcategory_id'])),
    ].whereType<Object>().join(' ').toLowerCase();
    return marketplaceSearchMatches(haystack, terms);
  });
  if (sort != MarketplaceSort.bestMatch || terms.isEmpty) {
    return sortMarketplace(matches, sort);
  }
  final byDate = sortMarketplace(matches, MarketplaceSort.newest);
  final ranked = byDate.indexed.map((entry) {
    final product = entry.$2;
    final nameScore = marketplaceNameScore(product['name']?.toString() ?? '', query);
    final metadata = [
      product['name'], product['supplier_name'], product['description'],
      categoryName(id(product['category_id'])), subcategoryName(id(product['subcategory_id'])),
    ].whereType<Object>().join(' ');
    final score = nameScore ?? (marketplaceSearchMatches(metadata, terms, fuzzy: false) ? 5 : 6);
    return (product, score, entry.$1);
  }).toList();
  ranked.sort((a, b) {
    final score = a.$2.compareTo(b.$2);
    return score == 0 ? a.$3.compareTo(b.$3) : score;
  });
  return ranked.map((entry) => entry.$1).toList();
}
