import 'marketplace_sort.dart';

/// Prefer the same subcategory, then other components in the same category.
/// Uncategorized listings do not have enough data for a relevant suggestion.
List<Map<String, dynamic>> relatedComponents(
  Map<String, dynamic> current,
  Iterable<Map<String, dynamic>> products,
) {
  final category = current['category_id']?.toString();
  final subcategory = current['subcategory_id']?.toString();
  final id = current['catalog_id']?.toString();
  if (category == null || category.isEmpty || id == null ||
      current['is_student_listing'] == true) {
    return [];
  }
  final candidates = sortMarketplace(
    products.where((p) => p['catalog_id']?.toString() != id &&
      p['is_student_listing'] != true &&
      p['category_id']?.toString() == category),
    MarketplaceSort.newest,
  );
  final ordered = [
    if (subcategory != null)
      ...candidates.where((p) => p['subcategory_id']?.toString() == subcategory),
    ...candidates.where((p) => subcategory == null ||
      p['subcategory_id']?.toString() != subcategory),
  ];
  return ordered.take(3).toList();
}
