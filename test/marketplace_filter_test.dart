import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/utils/marketplace_filter.dart';
import 'package:engibridge/utils/marketplace_sort.dart';

void main() {
  final products = <Map<String, dynamic>>[
    {'catalog_id': 'a', 'name': 'Arduino Mega', 'category_id': 1, 'subcategory_id': 2,
      'price_nis': 50, 'supplier_name': 'Student A', 'is_student_listing': true, 'item_condition': 'used'},
    {'catalog_id': 'b', 'name': 'Arduino Uno', 'category_id': 1, 'subcategory_id': 2,
      'price_nis': '30', 'supplier_name': 'Student B', 'is_student_listing': true, 'item_condition': 'new'},
    {'catalog_id': 'c', 'name': 'Arduino Mega', 'category_id': 1, 'subcategory_id': 2,
      'price_nis': 100, 'supplier_name': 'Supplier A', 'featured': true},
    {'catalog_id': 'd', 'name': 'Sensor', 'category_id': 3, 'supplier_name': 'Supplier A'},
  ];
  String category(int id) => id == 1 ? 'Boards' : 'Sensors';
  String subcategory(int id) => id == 2 ? 'Arduino' : '';
  List<dynamic> ids(List<Map<String, dynamic>> rows) => rows.map((p) => p['catalog_id']).toList();

  test('combines category, subcategory, condition, price and multiword search', () {
    expect(ids(filterMarketplace(products, query: 'mega boards', categoryId: 1,
      subcategoryId: 2, source: MarketplaceSource.students, condition: MarketplaceCondition.used,
      minPrice: 50, maxPrice: 50, categoryName: category, subcategoryName: subcategory)), ['a']);
  });
  test('supplier and condition are distinct; missing prices excluded by bounds', () {
    expect(ids(filterMarketplace(products, source: MarketplaceSource.suppliers,
      supplier: 'Supplier A', minPrice: 0, categoryName: category, subcategoryName: subcategory)), ['c']);
    expect(ids(filterMarketplace(products, condition: MarketplaceCondition.newItem,
      categoryName: category, subcategoryName: subcategory)), ['b']);
  });
  test('featured is independent of source and price filters', () {
    expect(ids(filterMarketplace(products, source: MarketplaceSource.suppliers, featuredOnly: true,
      maxPrice: 100, categoryName: category, subcategoryName: subcategory)), ['c']);
    expect(ids(filterMarketplace(products, source: MarketplaceSource.students, featuredOnly: true,
      categoryName: category, subcategoryName: subcategory)), isEmpty);
  });
  test('matches transposed letters and preserves model number distinctions', () {
    expect(ids(filterMarketplace(products, query: 'ardunio uno',
      categoryName: category, subcategoryName: subcategory)), ['b']);
    expect(ids(filterMarketplace(products, query: 'Arduino 2560',
      categoryName: category, subcategoryName: subcategory)), isEmpty);
  });
  test('best match prioritizes name prefix over substring and metadata', () {
    final rows = [
      {'catalog_id': 'bread', 'name': 'Breadboard', 'created_at': '2026-11-29'},
      {'catalog_id': 'pico', 'name': 'Pico', 'description': 'Arduino board'},
      {'catalog_id': 'uno', 'name': 'Arduino Uno', 'created_at': '2026-11-01'},
    ];
    expect(ids(filterMarketplace(rows, query: 'ard', sort: MarketplaceSort.bestMatch,
      categoryName: category, subcategoryName: subcategory)), ['uno', 'bread', 'pico']);
    expect(ids(filterMarketplace(rows, query: 'ard', sort: MarketplaceSort.newest,
      categoryName: category, subcategoryName: subcategory)), ['bread', 'uno', 'pico']);
  });
  test('sorts filtered matches and preserves original records', () {
    expect(ids(filterMarketplace(products, categoryId: 1, sort: MarketplaceSort.priceLow,
      categoryName: category, subcategoryName: subcategory)), ['b', 'a', 'c']);
    expect(products.first['catalog_id'], 'a');
  });
}
