enum MarketplaceSort {
  newest('Newest first'),
  bestMatch('Best match'),
  priceLow('Price: low to high'),
  priceHigh('Price: high to low'),
  name('Name: A–Z');

  const MarketplaceSort(this.label);
  final String label;
}

List<Map<String, dynamic>> sortMarketplace(
  Iterable<Map<String, dynamic>> items, MarketplaceSort order,
) {
  final result = items.toList();
  double? price(Map<String, dynamic> row) {
    final value = double.tryParse('${row['price_nis']}');
    return value != null && value.isFinite ? value : null;
  }
  DateTime? created(Map<String, dynamic> row) =>
      DateTime.tryParse('${row['created_at']}');
  int compareNullable<T extends Comparable<T>>(T? a, T? b, bool descending) {
    if (a == null) return b == null ? 0 : 1;
    if (b == null) return -1;
    return descending ? b.compareTo(a) : a.compareTo(b);
  }
  result.sort((a, b) {
    // DateTime and double have wider Comparable interfaces, so compare
    // their normalized numeric keys instead.
    final comparison = switch (order) {
      MarketplaceSort.newest || MarketplaceSort.bestMatch => compareNullable<num>(
        created(a)?.microsecondsSinceEpoch, created(b)?.microsecondsSinceEpoch, true),
      MarketplaceSort.priceLow => compareNullable<num>(price(a), price(b), false),
      MarketplaceSort.priceHigh => compareNullable<num>(price(a), price(b), true),
      MarketplaceSort.name => 0,
    };
    if (comparison != 0) return comparison;
    final names = '${a['name']}'.toLowerCase().compareTo('${b['name']}'.toLowerCase());
    return names != 0 ? names : '${a['catalog_id']}'.compareTo('${b['catalog_id']}');
  });
  return result;
}
