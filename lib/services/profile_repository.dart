import '../models/user_profile.dart';
import 'auth_session.dart';

/// Profile data is owned by NestJS/PostgreSQL, not legacy Supabase Auth.
class ProfileRepository {
  const ProfileRepository(this._session);
  final AuthSession _session;

  Future<UserProfile> getCurrentProfile() async {
    final user = _session.user;
    if (user == null) throw StateError('Sign in to view your profile');
    return UserProfile(id: user.id, displayName: user.name);
  }

  Future<UserProfile> updateDisplayName(String input) async {
    final name = UserProfile.normalizeDisplayName(input);
    await _session.updateDisplayName(name);
    return getCurrentProfile();
  }
}
