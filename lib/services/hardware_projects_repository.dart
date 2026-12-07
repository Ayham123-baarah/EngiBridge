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
      if (type != null) 'type': type,
    }).toString();
    final data = mine ? await authSession.authorizedRequest('GET', route) : await publicRequest(route);
    return HardwareProjectPage.fromJson(data);
  }

  Future<HardwareProject> detail(String id, {bool mine = false}) async {
    final route = '/projects/${mine ? 'mine/' : ''}${Uri.encodeComponent(id)}';
    final data = mine ? await authSession.authorizedRequest('GET', route) : await publicRequest(route);
    return HardwareProject.fromJson(data);
  }

  Future<HardwareProject> createDraft({
    required String title, required String type, required int categoryId,
    required String shortDescription,
  }) async => HardwareProject.fromJson(await authSession.authorizedRequest('POST', '/projects', body: {
    'title': title.trim(), 'type': type, 'categoryId': categoryId,
    'shortDescription': shortDescription.trim(),
  }));

  // Only resolve the application's own public project image paths.
  String? coverUrl(HardwareProject project) {
    final path = project.coverImageUrl;
    if (path == null) return null;
    final uri = Uri.tryParse(path);
    if (uri == null || uri.hasAuthority || uri.hasScheme || uri.hasQuery || uri.hasFragment ||
        !RegExp(r'^/projects/[a-f0-9-]{36}/images/[a-f0-9-]{36}$').hasMatch(uri.path) ||
        !uri.path.startsWith('/projects/${project.id}/images/')) return null;
    return Uri.parse(const String.fromEnvironment('API_BASE_URL',
      defaultValue: 'http://localhost:3000')).resolve(uri.path).toString();
  }
}
