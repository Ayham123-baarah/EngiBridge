import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/utils/marketplace_sort.dart';

void main() {
  final rows = <Map<String, dynamic>>[
    {'catalog_id': 'a', 'name': 'Zeta', 'price_nis': '2', 'created_at': '2026-11-01'},
    {'catalog_id': 'b', 'name': 'Alpha', 'price_nis': '10', 'created_at': '2026-11-03'},
    {'catalog_id': 'c', 'name': 'Beta'},
  ];
  List<dynamic> ids(MarketplaceSort order) =>
    sortMarketplace(rows, order).map((p) => p['catalog_id']).toList();
  test('sorts by actual dates with missing values last', () {
    expect(ids(MarketplaceSort.newest), ['b', 'a', 'c']);
  });
  test('sorts numeric prices in both directions and preserves input', () {
    expect(ids(MarketplaceSort.priceLow), ['a', 'b', 'c']);
    expect(ids(MarketplaceSort.priceHigh), ['b', 'a', 'c']);
    expect(ids(MarketplaceSort.name), ['b', 'c', 'a']);
    expect(rows.first['catalog_id'], 'a');
  });
}
