import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/services/comparison_store.dart';

void main() {
  test('selection is ordered, distinct by source, limited to four and removable', () {
    final store = ComparisonStore();
    addTearDown(store.dispose);
    var changes = 0;
    store.addListener(() => changes++);
    ComparisonSelection item(String key) => ComparisonSelection(key: key, name: key);
    for (final key in ['catalog:a', 'listing:a', 'catalog:b', 'catalog:c']) {
      expect(store.toggle(item(key)), isTrue);
    }
    expect(store.toggle(item('catalog:d')), isFalse);
    expect(changes, 4);
    expect(store.items.map((i) => i.key), ['catalog:a', 'listing:a', 'catalog:b', 'catalog:c']);
    expect(store.toggle(item('listing:a')), isTrue);
    expect(store.toggle(item('catalog:d')), isTrue);
    store.remove('catalog:b');
    expect(store.contains('catalog:b'), isFalse);
    store.clear();
    expect(store.items, isEmpty);
  });
  test('catalog and student references cannot collide', () {
    expect(comparisonProductKey({'id': 'x'}), 'catalog:x');
    expect(comparisonProductKey({'id': 'listing:x', 'isStudentListing': true}), 'listing:x');
  });
}
