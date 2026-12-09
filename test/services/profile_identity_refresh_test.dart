import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/models/profile_identity.dart';
import 'package:engibridge/services/auth_session.dart';
import 'package:engibridge/services/profile_identity_repository.dart';

void main() {
  const profile = ProfileIdentity(id: 'member', name: 'Engineer');
  test('public profile refresh retries a temporary connection failure once', () async {
    var calls = 0;
    final result = await retryPublicProfileRead(() async {
      if (++calls == 1) {
        throw const AuthApiException('Cannot reach the server. Check the API URL.');
      }
      return profile;
    });
    expect(result, same(profile));
    expect(calls, 2);
  });

  test('public profile refresh does not retry authorization failures', () async {
    var calls = 0;
    await expectLater(retryPublicProfileRead(() async {
      calls++;
      throw const AuthApiException('Access denied', statusCode: 403);
    }), throwsA(isA<AuthApiException>()));
    expect(calls, 1);
  });

  test('public profile refresh reports a persistent server failure', () async {
    var calls = 0;
    await expectLater(retryPublicProfileRead(() async {
      calls++;
      throw const AuthApiException('Unavailable', statusCode: 503);
    }), throwsA(isA<AuthApiException>()));
    expect(calls, 2);
  });
}
