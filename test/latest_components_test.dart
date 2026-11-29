import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/utils/latest_components.dart';

void main() {
  test('selects four newest by creation, not name, image or update date', () {
    final rows = <Map<String, dynamic>>[
      {'id': 'a', 'name': 'A', 'createdAt': '2026-11-01T00:00:00Z',
        'updatedAt': '2026-11-27T00:00:00Z', 'featured': true},
      {'id': 'b', 'createdAt': '2026-11-25T00:00:00Z'},
      {'id': 'c', 'createdAt': '2026-11-26T00:00:00Z', 'imageUrl': null},
      {'id': 'd', 'createdAt': '2026-11-24T00:00:00Z'},
    ];
    expect(latestComponents(rows).map((row) => row['id']), ['c', 'b', 'd', 'a']);
    expect(rows.first['id'], 'a');
  });

  test('allows a larger recent carousel without changing default limit', () {
    final rows = List.generate(15, (i) => <String, dynamic>{'id': i});
    expect(latestComponents(rows).length, 4);
    expect(latestComponents(rows, limit: 12).length, 12);
  });

  test('handles missing dates and uses stable IDs for equal dates', () {
    final rows = <Map<String, dynamic>>[
      {'id': 'z'},
      {'id': 'b', 'createdAt': '2026-11-25T00:00:00Z'},
      {'id': 'a', 'createdAt': '2026-11-25T00:00:00Z'},
    ];
    expect(latestComponents(rows).map((row) => row['id']), ['a', 'b', 'z']);
    expect(latestComponents([]), isEmpty);
    expect(latestComponents(rows.take(1)).length, 1);
  });
}
