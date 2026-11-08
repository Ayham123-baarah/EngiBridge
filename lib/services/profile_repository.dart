import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/user_profile.dart';

/// All app profile access goes through this repository, not auth.userMetadata.
///
/// The id filter makes queries specific; database RLS is the security
/// boundary and independently restricts which rows users may access.
class ProfileRepository {
  const ProfileRepository(this._client);

  final SupabaseClient _client;

  Future<UserProfile> getCurrentProfile() async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw StateError('A signed-in user is required to read a profile');
    }

    final row = await _client
        .from('profiles')
        .select('id, display_name')
        .eq('id', user.id)
        .single();

    return UserProfile.fromJson(row);
  }

  /// Change ONLY the current user's display name, returning the saved row.
  ///
  /// Flutter validates input for a friendly error, and PostgreSQL enforces
  /// the length/trim check, UPDATE column grant, and RLS independently.
  Future<UserProfile> updateDisplayName(String input) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw StateError('A signed-in user is required to update a profile');
    }

    final displayName = UserProfile.normalizeDisplayName(input);
    final row = await _client
        .from('profiles')
        .update({'display_name': displayName})
        .eq('id', user.id)
        .select('id, display_name')
        .single();

    return UserProfile.fromJson(row);
  }
}
