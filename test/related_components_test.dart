import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/utils/related_components.dart';

void main() {
  final current = <String, dynamic>{
    'catalog_id': 'current', 'category_id': 1, 'subcategory_id': 2,
  };
  final products = <Map<String, dynamic>>[
    current,
    {'catalog_id': 'same', 'category_id': 1, 'subcategory_id': 2,
      'created_at': '2026-11-01'},
    {'catalog_id': 'newer', 'category_id': 1, 'subcategory_id': 3,
      'created_at': '2026-11-03'},
    {'catalog_id': 'older', 'category_id': 1, 'subcategory_id': 3,
      'created_at': '2026-11-02'},
    {'catalog_id': 'fourth', 'category_id': 1, 'subcategory_id': 3,
      'created_at': '2026-11-01'},
    {'catalog_id': 'unrelated', 'category_id': 5},
    {'catalog_id': 'listing:1', 'category_id': 1, 'is_student_listing': true},
  ];
  test('prefers same subcategory and returns at most three other products', () {
    expect(relatedComponents(current, products).map((p) => p['catalog_id']),
      ['same', 'newer', 'older']);
  });
  test('uncategorized listings have no suggestions; categorized students do', () {
    expect(relatedComponents({'catalog_id': 'x'}, products), isEmpty);
    expect(relatedComponents({...current, 'is_student_listing': true}, products).map((p) => p['catalog_id']), ['same', 'newer', 'older']);
    expect(relatedComponents(current, [current]), isEmpty);
  });
}
