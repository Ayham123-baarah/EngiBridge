/// App-specific, RLS-protected user profile. Auth data stays in Supabase Auth.
class UserProfile {
  const UserProfile({
    required this.id,
    required this.displayName,
  });

  final String id;
  final String displayName;

  /// Match public.profiles' 2–80 character length and trimmed-name checks.
  ///
  /// Dart's String.length counts UTF-16 code units. PostgreSQL char_length
  /// counts Unicode code points, so use runes.length for a closer match.
  static String normalizeDisplayName(String input) {
    final name = input.trim();
    final length = name.runes.length;
    if (length < 2 || length > 80) {
      throw const FormatException('Display name must be 2–80 characters');
    }
    return name;
  }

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
