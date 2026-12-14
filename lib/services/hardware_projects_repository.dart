import 'sound_service.dart';
import 'dart:typed_data';
import '../models/hardware_project.dart';
import 'auth_session.dart';

class HardwareProjectsRepository {
  const HardwareProjectsRepository();

  Future<Map<String, dynamic>> publicRequest(String path) async {
    final api = AuthApi();
    try { return await api.request('GET', path); }
    finally { api.close(); }
  }

  Future<List<HardwareProjectCategory>> categories() async {
    final response = await publicRequest('/projects/categories');
    return List<HardwareProjectCategory>.unmodifiable((response['items'] as List).map((row) =>
      HardwareProjectCategory.fromJson(Map<String, dynamic>.from(row as Map))));
  }

  Future<HardwareProjectPage> page({
    bool mine = false, int page = 1, String query = '', int? categoryId, String? type,
  }) async {
    final route = Uri(path: mine ? '/projects/mine' : '/projects/approved', queryParameters: {
      'page': '$page', 'limit': '12',
      if (query.trim().isNotEmpty) 'q': query.trim(),
      if (categoryId != null) 'categoryId': '$categoryId',
      'type': ?type,
    }).toString();
    final data = mine ? await authSession.authorizedRequest('GET', route) : await publicRequest(route);
    return HardwareProjectPage.fromJson(data);
  }

  Future<HardwareProjectPage> ownerPublishedPage(String ownerId, {int page = 1}) async {
    final route = Uri(path: '/projects/by-owner/${Uri.encodeComponent(ownerId)}',
      queryParameters: {'page': '$page', 'limit': '3'}).toString();
    return HardwareProjectPage.fromJson(await publicRequest(route));
  }

  Future<HardwareProjectPage> savedPage({int page = 1, String query = '',
      int? categoryId, String? type}) async {
    final route = Uri(path: '/projects/saved', queryParameters: {
      'page': '$page', 'limit': '12',
      if (query.trim().isNotEmpty) 'q': query.trim(),
      if (categoryId != null) 'categoryId': '$categoryId',
      'type': ?type,
    }).toString();
    return HardwareProjectPage.fromJson(await authSession.authorizedRequest('GET', route));
  }

  Future<List<Map<String, dynamic>>> team(String id) async {
    final result = await authSession.authorizedRequest('GET', '/projects/$id/team');
    return [
      if (result['owner'] is Map) {'id': 'owner', 'status': 'OWNER', 'user': result['owner']},
      ...projectRows(result['items']),
    ];
  }

  Future<List<Map<String, dynamic>>> searchMembers(String query) async {
    final path = Uri(path: '/profiles/search', queryParameters: {'q': query.trim()}).toString();
    return projectRows((await authSession.authorizedRequest('GET', path))['items']);
  }

  Future<void> inviteUser(String id, String userId) async {
    await authSession.authorizedRequest('POST', '/projects/$id/team/users/${Uri.encodeComponent(userId)}', body: {});
  }

  Future<void> inviteMember(String id, String email) async {
    await authSession.authorizedRequest('POST', '/projects/$id/team', body: {'email': email.trim()});
  }

  Future<void> cancelInvitation(String id, String memberId) async {
    await authSession.authorizedRequest('PATCH', '/projects/$id/team/$memberId/cancel', body: {});
  }

  Future<List<Map<String, dynamic>>> invitations() async =>
    projectRows((await authSession.authorizedRequest('GET', '/projects/invitations'))['items']);

  Future<void> respondInvitation(String memberId, bool accept) async {
    await authSession.authorizedRequest('PATCH', '/projects/invitations/$memberId/respond', body: {'accept': accept});
  }

  Future<void> leaveTeam(String memberId) async {
    await authSession.authorizedRequest('PATCH', '/projects/invitations/$memberId/leave', body: {});
  }

  Future<Set<String>> savedIds() async {
    final data = await authSession.authorizedRequest('GET', '/projects/saved/ids');
    return (data['items'] as List).cast<String>().toSet();
  }

  Future<void> setSaved(String id, bool saved) async {
    await authSession.authorizedRequest('PUT', '/projects/${Uri.encodeComponent(id)}/save',
      body: {'saved': saved});
  }

  Future<Map<String, dynamic>> likeState(String id) =>
    authSession.authorizedRequest('GET', '/projects/${Uri.encodeComponent(id)}/like');

  Future<Map<String, dynamic>> setLiked(String id, bool liked) =>
    soundService.feedback(() => authSession.authorizedRequest('PUT',
      '/projects/${Uri.encodeComponent(id)}/like', body: {'liked': liked}), EngiSound.interaction);

  Future<Map<String, dynamic>> likes(String id, {int page = 1}) =>
    authSession.authorizedRequest('GET', '/projects/${Uri.encodeComponent(id)}/likes?page=$page');

  Future<Map<String, dynamic>> comments(String id, {int page = 1, String? parentId}) =>
    authSession.authorizedRequest('GET', Uri(path: '/projects/$id/comments',
      queryParameters: {'page': '$page', 'parentId': ?parentId}).toString());

  Future<void> comment(String id, String body, {String? parentId}) async {
    await soundService.feedback(() => authSession.authorizedRequest('POST', '/projects/$id/comments',
      body: {'body': body, 'parentId': ?parentId}), EngiSound.send);
  }

  Future<Map<String,dynamic>> setCommentLiked(String id, String commentId, bool liked) =>
    soundService.feedback(() => authSession.authorizedRequest('PUT', '/projects/$id/comments/$commentId/like',
      body: {'liked':liked}), EngiSound.interaction);

  Future<void> deleteComment(String id, String commentId) async {
    await authSession.authorizedRequest('DELETE', '/projects/$id/comments/$commentId');
  }

  Future<void> report(String id, String reason, String detail, {String? commentId}) async {
    final suffix = commentId == null ? '' : '/comments/$commentId';
    await authSession.authorizedRequest('POST', '/projects/$id$suffix/report', body: {'reason': reason, 'detail': detail});
  }

  Future<void> removeMember(String id, String memberId) async {
    await authSession.authorizedRequest('PATCH', '/projects/$id/team/$memberId/remove', body: {});
  }

  Future<HardwareProject> detail(String id, {bool mine = false}) async {
    final route = '/projects/${mine ? 'mine/' : ''}${Uri.encodeComponent(id)}';
    final data = mine ? await authSession.authorizedRequest('GET', route) : await publicRequest(route);
    return HardwareProject.fromJson(data);
  }

  Future<HardwareProject> createDraft({
    required String title, required String type, required int categoryId,
    required String shortDescription,
  }) async => soundService.feedback(() async => HardwareProject.fromJson(await authSession.authorizedRequest('POST', '/projects', body: {
    'title': title.trim(), 'type': type, 'categoryId': categoryId,
    'shortDescription': shortDescription.trim(),
  })),EngiSound.success);

  Future<HardwareProject> createFullDraft(Map<String, dynamic> body) async =>
      soundService.feedback(() async => HardwareProject.fromJson(await authSession.authorizedRequest('POST', '/projects', body: body)),EngiSound.success);

  Future<Map<String, dynamic>> mutate(String id, String suffix, int revision,
      {String method = 'PATCH', Map<String, dynamic> data = const {}}) =>
    authSession.authorizedRequest(method, '/projects/${Uri.encodeComponent(id)}$suffix',
      body: {...data, 'revision': revision});

  Future<Map<String, dynamic>> privateContent(String id, String suffix) =>
    authSession.authorizedRequest('GET', '/projects/${Uri.encodeComponent(id)}$suffix');

  Future<Map<String, dynamic>> upload(String id, String suffix, int revision,
      String field, String filename, Uint8List bytes, {Map<String, String> fields = const {}}) =>
    authSession.uploadProjectFile('/projects/${Uri.encodeComponent(id)}$suffix',
      field, filename, bytes, {...fields, 'revision': '$revision'});

  Future<List<Map<String, dynamic>>> ownerComponents(String id) async =>
    projectRows((await authSession.authorizedRequest('GET', '/projects/mine/${Uri.encodeComponent(id)}/components'))['items']);

  Future<Uint8List> privateImage(String path) => authSession.privateProjectImage(path);

  Future<List<Map<String, dynamic>>> availableParts() async {
    final responses = await Future.wait([
      publicRequest('/catalog/components'), publicRequest('/marketplace/approved'),
    ]);
    final api = AuthApi();
    try {
      return [
        for (final row in projectRows(responses[0]['items']))
          {'componentName': row['name'], 'catalogComponentId': row['id'], 'source': 'Catalog',
            'imageUrl': api.resolveCatalogImage(row['imageUrl']), 'supplier': row['supplierName']},
        for (final row in projectRows(responses[1]['items']))
          {'componentName': row['title'], 'marketplaceListingId': row['id'], 'source': 'Marketplace',
            'imageUrl': (row['imageUrls'] as List? ?? []).map(api.resolveListingImage).whereType<String>().firstOrNull,
            'supplier': (row['seller'] as Map?)?['name']},
      ];
    } finally { api.close(); }
  }

  // Only resolve the application's own public project image paths.
  String? coverUrl(HardwareProject project) {
    final path = project.coverImageUrl;
    if (path == null) return null;
    final uri = Uri.tryParse(path);
    if (uri == null || uri.hasAuthority || uri.hasScheme || uri.hasQuery || uri.hasFragment ||
        !RegExp(r'^/projects/[a-f0-9-]{36}/images/[a-f0-9-]{36}$').hasMatch(uri.path) ||
        !uri.path.startsWith('/projects/${project.id}/images/')) {
      return null;
    }
    return Uri.parse(const String.fromEnvironment('API_BASE_URL',
      defaultValue: 'http://localhost:3000')).resolve(uri.path).toString();
  }
}

List<Map<String, dynamic>> projectRows(Object? value) =>
    (value as List).map((row) => Map<String, dynamic>.from(row as Map)).toList();
