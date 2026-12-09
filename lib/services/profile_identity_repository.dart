import 'dart:typed_data';
import '../models/profile_identity.dart';
import 'auth_session.dart';

class ProfileIdentityRepository {
  const ProfileIdentityRepository();
  Future<ProfileIdentity> mine() async => ProfileIdentity.fromJson(
    await authSession.authorizedRequest('GET', '/profiles/me'));
  Future<ProfileIdentity> view(String id) async => ProfileIdentity.fromJson(
    await authSession.authorizedRequest('GET', '/profiles/${Uri.encodeComponent(id)}'));
  Future<ProfileIdentity> save(Map<String, dynamic> data) async => ProfileIdentity.fromJson(
    await authSession.authorizedRequest('PATCH', '/profiles/me', body: data));
  Future<ProfileIdentity> upload(String kind, Uint8List bytes) async => ProfileIdentity.fromJson(
    await authSession.uploadProfilePhoto(kind, bytes));
  Future<ProfileIdentity> remove(String kind) async => ProfileIdentity.fromJson(
    await authSession.authorizedRequest('DELETE', '/profiles/me/photos/$kind'));
}

Future<ProfileIdentity> retryPublicProfileRead(
  Future<ProfileIdentity> Function() read,
) async {
  try {
    return await read();
  } on AuthApiException catch (error) {
    final status = error.statusCode;
    final transient = (status != null && status >= 500 && status <= 599) ||
      (status == null && (error.message.startsWith('Server timed out.') ||
        error.message.startsWith('Cannot reach the server.')));
    if (!transient) rethrow;
    return await read();
  }
}
