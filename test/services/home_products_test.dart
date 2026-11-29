import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:engibridge/services/auth_session.dart';
import 'package:engibridge/services/home_products.dart';
import 'package:engibridge/utils/latest_components.dart';

void main() {
  test('Home combines approved listings and catalog by creation date with correct cover and ID', () async {
    const id = 'ada0e5be-a10e-4a51-9dc9-f6c1ce12a861';
    const cover = '/marketplace/$id/images/b5e8ef02-5fc7-4b9d-9808-833c9454cb81.webp';
    const other = '/marketplace/$id/images/ada0e5be-a10e-4a51-9dc9-f6c1ce12a861.webp';
    final requested = <String>[];
    final api = AuthApi(baseUrl: 'http://localhost:3000',
      client: MockClient((request) async {
        requested.add(request.url.path);
        final List<Map<String, dynamic>> items = switch (request.url.path) {
          '/catalog/components' => [
            {'id': 10, 'name': 'Motor', 'categoryId': 1, 'priceNis': 12,
              'createdAt': '2026-11-25T00:00:00Z'},
            {'id': 11, 'name': 'Relay', 'categoryId': 1, 'priceNis': 15,
              'createdAt': '2026-11-27T00:00:00Z'},
          ],
          '/catalog/categories' => [{'id': 1, 'name': 'Electronics'}],
          '/marketplace/approved' => [
            {'id': id, 'title': 'Student Arduino', 'priceIls': '45.00',
              'createdAt': '2026-11-28T00:00:00Z', 'categoryId': 1, 'seller': {'id': 'seller-1', 'name': 'Student A'}, 'imageUrls': [cover, other]},
            {'id': 'older', 'title': 'Old listing', 'priceIls': 20,
              'createdAt': '2026-11-20T00:00:00Z', 'imageUrls': []},
          ],
          _ => throw StateError('Unexpected endpoint'),
        };
        return http.Response(jsonEncode({'items': items}), 200);
      }));
    addTearDown(api.close);
    final products = await loadHomeProducts(api);
    expect(requested, unorderedEquals([
      '/catalog/components', '/catalog/categories', '/marketplace/approved',
    ]));
    final latest = latestComponents(products);
    expect(latest.map((p) => p['id']), ['listing:$id', 11, 10, 'listing:older']);
    expect(latest.first['resolvedImageUrl'], 'http://localhost:3000$cover');
    expect(latest.first['priceNis'], '45.00');
    expect(latest.first['sellerId'], 'seller-1');
    expect(latest.first['resolvedImageUrls'], ['http://localhost:3000$cover', 'http://localhost:3000$other']);
    expect(latest.first['categoryName'], 'Electronics');
    expect(latest.first['isStudentListing'], isTrue);
    expect(latest[1]['isStudentListing'], isNot(true));
    expect(products.last['categoryName'], 'Student listing');
    expect(latest[1]['categoryName'], 'Electronics');
    expect(products.last['resolvedImageUrl'], isNull);
  });
}
