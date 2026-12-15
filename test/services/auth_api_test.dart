import 'dart:convert';
import 'dart:typed_data';
import 'package:engibridge/models/listing_photo.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:engibridge/services/auth_session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('remember me controls persisted token, not the active session', () async {
    FlutterSecureStorage.setMockInitialValues({});
    const storage = FlutterSecureStorage();
    const key = 'engibridge_nest_access_token';
    final api = AuthApi(client: MockClient((request) async {
      expect(jsonDecode(request.body)['email'], 'engineer.1');
      return http.Response(jsonEncode({'accessToken':'signed.jwt','user':{
        'id':'user-id','name':'Student','email':'student@example.com','role':'USER',
      }}),200);
    }));
    final session = AuthSession(api:api, storage:storage);
    await session.login('engineer.1','Example123',rememberMe:true);
    expect(await storage.read(key:key),'signed.jwt');
    await session.login('engineer.1','Example123',rememberMe:false);
    expect(await storage.read(key:key),isNull);
    expect(session.isAuthenticated,isTrue);
    session.dispose();
  });

  test('listing image paths are restricted to API-owned public photos', () {
    final api = AuthApi(baseUrl: 'http://localhost:3000');
    const id = 'ada0e5be-a10e-4a51-9dc9-f6c1ce12a861';
    const name = 'b5e8ef02-5fc7-4b9d-9808-833c9454cb81.webp';
    const path = '/marketplace/$id/images/$name';
    expect(api.resolveListingImage(path), 'http://localhost:3000$path');
    expect(api.resolveListingImage('/marketplace/$id/private-images/$name'), isNull);
    expect(api.resolveListingImage('https://example.com$path'), isNull);
    expect(api.resolveListingImage('$path?token=secret'), isNull);
    api.close();
  });

  test('multipart upload preserves ordered photo names and uses bearer authorization', () async {
    final api = AuthApi(
      baseUrl: 'http://localhost:3000',
      client: MockClient((request) async {
        expect(request.url.path, '/marketplace/with-images');
        expect(request.method, 'POST');
        expect(request.headers['Authorization'], 'Bearer token123');
        expect(request.headers['content-type'], startsWith('multipart/form-data;'));
        expect(request.body, contains('name="details"'));
        expect(request.body.indexOf('filename="cover.png"'), greaterThanOrEqualTo(0));
        expect(request.body.indexOf('filename="other.png"'),
          greaterThan(request.body.indexOf('filename="cover.png"')));
        return http.Response('{"id":"listing"}', 201);
      }),
    );
    final result = await api.uploadListing({'title': 'Test component'}, [
      ListingPhoto(name: 'cover.png', bytes: Uint8List.fromList([65, 66])),
      ListingPhoto(name: 'other.png', bytes: Uint8List.fromList([67, 68])),
    ], 'token123');
    expect(result['id'], 'listing');
    api.close();
  });

  test('unnamed image still has a multipart filename', () async {
    final api = AuthApi(
      client: MockClient((request) async {
        expect(request.body, contains('filename="photo-1.img"'));
        return http.Response('{"id":"listing"}', 201);
      }),
    );
    await api.uploadListing({'title': 'Test component'}, [
      ListingPhoto(name: '', bytes: Uint8List.fromList([65])),
    ], 'token123');
    api.close();
  });

  test('login sends credentials and parses a token', () async {
    final api = AuthApi(
      baseUrl: 'http://localhost:3000',
      client: MockClient((request) async {
        expect(request.url.path, '/auth/login');
        expect(request.method, 'POST');
        expect(jsonDecode(request.body), {
          'email': 'student@example.com',
          'password': 'Password123',
        });
        return http.Response(
          jsonEncode({
            'accessToken': 'signed.jwt',
            'user': {
              'id': 'user-id',
              'name': 'Student',
              'email': 'student@example.com',
              'role': 'USER',
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final result = await api.login(
      email: 'student@example.com',
      password: 'Password123',
    );
    expect(result['accessToken'], 'signed.jwt');
    api.close();
  });

  test('register submits the NestJS required fields', () async {
    final api = AuthApi(
      baseUrl: 'http://localhost:3000',
      client: MockClient((request) async {
        expect(request.url.path, '/auth/register');
        expect(jsonDecode(request.body), {
          'name': 'Student',
          'email': 'student@example.com',
          'password': 'Password123',
        });
        return http.Response('{"message":"Account created successfully"}', 201);
      }),
    );
    final result = await api.register(
      name: 'Student',
      email: 'student@example.com',
      password: 'Password123',
    );
    expect(result['message'], 'Account created successfully');
    api.close();
  });

  test('error status exposes a safe API message', () async {
    final api = AuthApi(
      client: MockClient((_) async =>
          http.Response('{"message":"Invalid email or password"}', 401)),
    );
    await expectLater(
      api.login(email: 'a@b.com', password: 'bad'),
      throwsA(isA<AuthApiException>()
          .having((e) => e.statusCode, 'status code', 401)),
    );
    api.close();
  });

  test('authorized requests attach Bearer JWT', () async {
    final api = AuthApi(
      client: MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer token123');
        expect(request.url.path, '/auth/me');
        return http.Response(
          '{"id":"id","name":"Student","email":"student@example.com","role":"USER"}',
          200,
        );
      }),
    );
    final result = await api.me('token123');
    expect(result['role'], 'USER');
    api.close();
  });
}
