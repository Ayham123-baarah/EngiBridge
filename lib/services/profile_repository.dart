import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/user_profile.dart';

/// All app profile reads go through this repository, not auth.userMetadata.
///
/// The id filter makes the query specific; database RLS is the security
/// boundary and independently restricts which rows the user may read.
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
}
