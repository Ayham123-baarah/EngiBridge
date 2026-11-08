/// Public, app-specific user data. Authentication data stays in Supabase Auth.
class UserProfile {
  const UserProfile({
    required this.id,
    required this.displayName,
  });

  final String id;
  final String displayName;

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['display_name'];

    if (id is! String || id.isEmpty ||
        name is! String || name.trim().isEmpty) {
      throw const FormatException('Invalid profile data returned by server');
    }

    return UserProfile(id: id, displayName: name);
  }
}
