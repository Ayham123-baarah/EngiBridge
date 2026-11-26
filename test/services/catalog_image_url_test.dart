import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/services/auth_session.dart';

void main() {
  test('catalog images follow the configured API origin', () {
    final api = AuthApi(baseUrl: 'http://10.0.2.2:3000');
    addTearDown(api.close);
    final path = '/media/catalog/${List.filled(64, 'a').join()}.webp';
    expect(api.resolveCatalogImage(path), 'http://10.0.2.2:3000$path');
    expect(api.resolveCatalogImage('http://localhost:3000$path'),
        'http://10.0.2.2:3000$path');
    expect(api.resolveCatalogImage('https://example.com/image.png'),
        'https://example.com/image.png');
    expect(api.resolveCatalogImage('//evil.example$path'), isNull);
    expect(api.resolveCatalogImage('/media/catalog/../secret'), isNull);
    expect(api.resolveCatalogImage('http://example.com/image.png'), isNull);
    expect(api.resolveCatalogImage(null), isNull);
  });
}
