class ProfileIdentity {
  const ProfileIdentity({required this.id, required this.name, this.bio = '', this.university = '',
    this.major = '', this.skills = const [], this.githubUsername = '', this.username = '', this.createdAt,
    this.avatarUrl, this.coverUrl, this.listings = const []});
  final String id, name, bio, university, major, githubUsername, username;
  final List<String> skills;
  final DateTime? createdAt;
  final String? avatarUrl, coverUrl;
  final List<Map<String, dynamic>> listings;

  static String? mediaUrl(Object? path) {
    if (path is! String) return null;
    const uuid = r'[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}';
    if (!RegExp('^/profiles/$uuid/photos/(avatar|cover)/$uuid' r'$').hasMatch(path)) return null;
    return Uri.parse(const String.fromEnvironment('API_BASE_URL',
      defaultValue: 'http://localhost:3000')).resolve(path).toString();
  }

  factory ProfileIdentity.fromJson(Map<String, dynamic> data) => ProfileIdentity(
    id: data['id'] as String, name: data['name'] as String,
    username: data['username'] as String? ?? '',
    bio: data['bio'] as String? ?? '', university: data['university'] as String? ?? '',
    major: data['major'] as String? ?? '', githubUsername: data['githubUsername'] as String? ?? '',
    skills: List<String>.unmodifiable((data['skills'] as List? ?? []).whereType<String>()),
    createdAt: DateTime.tryParse(data['createdAt']?.toString() ?? ''),
    avatarUrl: mediaUrl(data['avatarUrl']), coverUrl: mediaUrl(data['coverUrl']),
    listings: (data['listings'] as List? ?? []).map((x) => Map<String, dynamic>.from(x as Map)).toList(),
  );
}
