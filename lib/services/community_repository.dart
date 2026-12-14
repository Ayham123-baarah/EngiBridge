import 'auth_session.dart';

class CommunityRepository {
  CommunityRepository({AuthSession? session}) : _session = session ?? authSession;
  final AuthSession _session;
  static const _root = '/community/posts';

  Future<Map<String, dynamic>> feed({String scope = 'all', String? type, String query = '', int page = 1}) =>
      _session.authorizedRequest('GET', Uri(path: _root, queryParameters: {
        'scope': scope, 'page': '$page', 'type': ?type,
        if (query.isNotEmpty) 'q': query,
      }).toString());

  Future<void> publish(String type, String body, {String? id}) async {
    await _session.authorizedRequest(id == null ? 'POST' : 'PATCH',
      id == null ? _root : '$_root/$id', body: {'type': type, 'body': body});
  }
  Future<void> remove(String id) async {
    await _session.authorizedRequest('DELETE', '$_root/$id');
  }
  Future<void> react(String id, String type, bool active) async {
    await _session.authorizedRequest('PUT', '$_root/$id/reaction', body: {'type': type, 'active': active});
  }
  Future<Map<String, dynamic>> comments(String id, {int page = 1}) =>
    _session.authorizedRequest('GET', '$_root/$id/comments?page=$page');
  Future<void> comment(String id, String body, {String? parentId}) async {
    await _session.authorizedRequest('POST', '$_root/$id/comments', body: {'body': body, 'parentId': ?parentId});
  }
  Future<Map<String, dynamic>> discover() => _session.authorizedRequest('GET', '/community/discover');
  Future<void> follow(String id, bool active) async {
    await _session.authorizedRequest('PUT', '/community/members/$id/follow', body: {'active': active});
  }
  Future<void> answer(String postId, String commentId, bool active) async {
    await _session.authorizedRequest('PUT', '$_root/$postId/answer', body: {'commentId': commentId, 'active': active});
  }
  Future<void> deleteComment(String id) async {
    await _session.authorizedRequest('DELETE', '/community/comments/$id');
  }
}

List<Map<String, dynamic>> communityItems(Map<String, dynamic> response) =>
  (response['items'] as List).map((row) => Map<String, dynamic>.from(row as Map)).toList();
