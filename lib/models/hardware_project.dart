import 'profile_identity.dart';

class HardwareProjectCategory {
  const HardwareProjectCategory({required this.id, required this.name});
  final int id;
  final String name;

  factory HardwareProjectCategory.fromJson(Map<String, dynamic> json) =>
      HardwareProjectCategory(id: json['id'] as int, name: json['name'] as String);
}

String hardwareProjectTypeLabel(String type) => switch (type) {
  'GRADUATION' => 'Graduation project',
  'COURSE' => 'Course project',
  'PERSONAL' => 'Personal project',
  _ => type,
};

String hardwareProjectStatusLabel(String status) => switch (status) {
  'DRAFT' => 'Draft',
  'PENDING' => 'Pending review',
  'APPROVED' => 'Published',
  'REJECTED' => 'Rejected',
  _ => status,
};

class ProjectTeamMember {
  const ProjectTeamMember({required this.id, required this.name, this.avatarUrl, this.username = ''});
  final String id, name, username;
  final String? avatarUrl;
}

class HardwareProject {
  const HardwareProject({
    required this.id, required this.title, required this.type,
    required this.category, required this.ownerName, this.ownerId, this.ownerAvatarUrl, this.ownerUsername = '',
    this.shortDescription = '', this.description = '', this.problem = '',
    this.solution = '', this.university = '', this.processor = '',
    this.technologies = const [], this.coverImageUrl, this.status,
    this.rejectionReason, this.revision, this.publishedAt,
    this.estimatedBuildCostIls, this.members = const [], this.canManage = true,
  });
  final String id, title, type, ownerName, shortDescription, description,
      problem, solution, university, processor, ownerUsername;
  final HardwareProjectCategory category;
  final List<String> technologies;
  final String? coverImageUrl, status, rejectionReason, ownerId, ownerAvatarUrl;
  final int? revision;
  final DateTime? publishedAt;
  final num? estimatedBuildCostIls;
  final List<ProjectTeamMember> members;
  final bool canManage;

  factory HardwareProject.fromJson(Map<String, dynamic> json) {
    final owner = Map<String, dynamic>.from(json['owner'] as Map);
    final rawCost = json['estimatedBuildCostIls'];
    return HardwareProject(
      id: json['id'] as String, title: json['title'] as String,
      type: json['type'] as String, ownerName: owner['name'] as String,
      ownerId: owner['id'] as String?,
      ownerAvatarUrl: ProfileIdentity.mediaUrl(owner['avatarUrl']),
      ownerUsername: owner['username'] as String? ?? '',
      canManage: json['canManage'] as bool? ?? true,
      members: List<ProjectTeamMember>.unmodifiable([
        for (final row in json['members'] as List? ?? [])
          if (row is Map && row['user'] is Map &&
              row['user']['id'] is String && row['user']['name'] is String &&
              row['user']['id'] != owner['id'])
            ProjectTeamMember(id: row['user']['id'] as String, name: row['user']['name'] as String,
              username: row['user']['username'] as String? ?? '',
              avatarUrl: ProfileIdentity.mediaUrl(row['user']['avatarUrl'])),
      ]),
      category: HardwareProjectCategory.fromJson(Map<String, dynamic>.from(json['category'] as Map)),
      shortDescription: json['shortDescription'] as String? ?? '',
      description: json['description'] as String? ?? '',
      problem: json['problem'] as String? ?? '', solution: json['solution'] as String? ?? '',
      university: json['university'] as String? ?? '', processor: json['processor'] as String? ?? '',
      technologies: List<String>.unmodifiable((json['technologies'] as List? ?? []).cast<String>()),
      coverImageUrl: json['coverImageUrl'] as String?,
      status: json['status'] as String?, rejectionReason: json['rejectionReason'] as String?,
      revision: json['revision'] as int?,
      publishedAt: DateTime.tryParse(json['publishedAt'] as String? ?? ''),
      estimatedBuildCostIls: rawCost == null ? null : num.tryParse(rawCost.toString()),
    );
  }
}

class HardwareProjectPage {
  const HardwareProjectPage({required this.items, required this.hasMore, this.categoryCounts});
  final List<HardwareProject> items;
  final bool hasMore;
  final Map<int, int>? categoryCounts;

  factory HardwareProjectPage.fromJson(Map<String, dynamic> json) => HardwareProjectPage(
    items: List<HardwareProject>.unmodifiable((json['items'] as List).map((row) =>
      HardwareProject.fromJson(Map<String, dynamic>.from(row as Map)))),
    hasMore: json['hasMore'] as bool,
    categoryCounts: json['categoryCounts'] is Map ? Map<int, int>.unmodifiable({
      for (final entry in (json['categoryCounts'] as Map).entries)
        int.parse(entry.key.toString()): entry.value as int,
    }) : null,
  );
}
