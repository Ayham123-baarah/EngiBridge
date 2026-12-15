import 'sound_service.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'auth_session.dart';

class CommunityRepository {
  CommunityRepository({AuthSession? session}) : _session = session ?? authSession;
  final AuthSession _session;
  static const _root = '/community/posts';

  Future<Map<String, dynamic>> feed({String scope = 'all', String? type, String query = '', int page = 1, String? authorId, String? postId}) =>
      _session.authorizedRequest('GET', Uri(path: _root, queryParameters: {
        'scope': scope, 'page': '$page', 'type': ?type, 'authorId': ?authorId, 'postId': ?postId,
        if (query.isNotEmpty) 'q': query,
      }).toString());

  Future<void> publish(String type, String body, {String? id, String? referenceKind,
      String? referenceId, List<({String name, Uint8List bytes})> files = const []}) async {
    final fields = <String, String>{'type': type, 'body': body,
      'referenceKind': ?referenceKind, 'referenceId': ?referenceId};
    if (files.isNotEmpty) {
      if (id != null) throw ArgumentError('New attachments are supported on new posts only');
      await _session.uploadCommunityPost(fields, files);
    } else {
      await _session.authorizedRequest(id == null ? 'POST' : 'PATCH',
        id == null ? _root : '$_root/$id', body: fields);
    }
  }

  Future<List<Map<String, dynamic>>> references(String kind, String q) async =>
    communityItems(await _session.authorizedRequest('GET', Uri(path: '/community/references',
      queryParameters: {'kind': kind, 'q': q}).toString()));

  Future<Uint8List> attachment(String postId, String id) async {
    final result = await _session.authorizedRequest('GET', '$_root/$postId/attachments/$id');
    final encoded = result['data'] as String;
    if (encoded.length > 7 * 1024 * 1024) throw const FormatException('Attachment exceeds size limit');
    final bytes = base64Decode(encoded);
    if (bytes.length > 5 * 1024 * 1024 || bytes.length != result['size']) {
      throw const FormatException('Invalid attachment size');
    }
    return bytes;
  }

  Future<void> removeAttachment(String postId, String id) async {
    await _session.authorizedRequest('DELETE', '$_root/$postId/attachments/$id');
  }
  Future<Map<String,dynamic>> activity() => _session.authorizedRequest('GET', '/notifications/activity');
  Future<void> markActivityItemRead(String eventKey, String createdAt) async {
    await _session.authorizedRequest('PUT', '/notifications/activity/read', body:{'eventKey':eventKey,'createdAt':createdAt});
  }
  Future<int> unreadActivityCount() async => (await activity())['unread'] as int;
  Future<void> markActivityRead(String through) async {
    await _session.authorizedRequest('PUT', '/notifications/activity/read-all', body: {'through': through});
  }
  Future<void> repost(String id) async {
    await _session.authorizedRequest('POST', '$_root/$id/repost');
  }
  Future<Map<String, dynamic>> social(String id) =>
    _session.authorizedRequest('GET', '/community/members/$id/social');
  Future<Map<String, dynamic>> connections(String id, bool followers, {int page = 1}) =>
    _session.authorizedRequest('GET', '/community/members/$id/${followers ? 'followers' : 'following'}?page=$page');
  Future<void> block(String id, bool active) async {
    await _session.authorizedRequest('PUT', '/community/members/$id/block', body: {'active': active});
  }
  Future<Map<String, dynamic>> blocked({int page = 1}) =>
    _session.authorizedRequest('GET', '/community/blocked?page=$page');
  Future<void> report(String kind, String id, String reason, String detail) async {
    await _session.authorizedRequest('POST', '/community/$kind/$id/report',
      body: {'reason': reason, 'detail': detail});
  }
  Future<Map<String, dynamic>> reportPage({required String scope, bool resolved = false, int page = 1}) =>
    _session.authorizedRequest('GET', Uri(path: '/community/reports', queryParameters: {
      'scope': scope, 'status': resolved ? 'resolved' : 'pending', 'page': '$page',
    }).toString());
  Future<Map<String, dynamic>> reports() => _session.authorizedRequest('GET', '/community/reports');
  Future<void> restoreReportedListing(String reportId, int revision, String reason) async {
    await _session.authorizedRequest('PATCH','/community/reports/$reportId/restore-listing',
      body:{'revision':revision,'reason':reason});
  }
  Future<void> resolveReport(String id, String action) async {
    await _session.authorizedRequest('PATCH', '/community/reports/$id', body: {'action': action});
  }
  Future<void> remove(String id) async {
    await _session.authorizedRequest('DELETE', '$_root/$id');
  }
  Future<void> react(String id, String type, bool active) async {
    await _session.authorizedRequest('PUT', '$_root/$id/reaction', body: {'type': type, 'active': active});
  }
  Future<Map<String, dynamic>> likes(String id, {int page = 1}) =>
    _session.authorizedRequest('GET', '$_root/$id/likes?page=$page');
  Future<Map<String, dynamic>> comments(String id, {int page = 1}) =>
    _session.authorizedRequest('GET', '$_root/$id/comments?page=$page');
  Future<void> comment(String id, String body, {String? parentId}) async {
    await _session.authorizedRequest('POST', '$_root/$id/comments', body: {'body': body, 'parentId': ?parentId});
  }
  Future<Map<String, dynamic>> discover() => _session.authorizedRequest('GET', '/community/discover');
  Future<void> follow(String id, bool active) async {
    await _session.authorizedRequest('PUT', '/community/members/$id/follow', body: {'active': active});
    if (active) { soundService.play(EngiSound.interaction); }
  }
  Future<void> answer(String postId, String commentId, bool active) async {
    await _session.authorizedRequest('PUT', '$_root/$postId/answer', body: {'commentId': commentId, 'active': active});
  }
  Future<void> likeComment(String id, bool active) async {
    await _session.authorizedRequest('PUT', '/community/comments/$id/like', body: {'active':active});
  }
  Future<void> deleteComment(String id) async {
    await _session.authorizedRequest('DELETE', '/community/comments/$id');
  }
}

List<Map<String, dynamic>> communityItems(Map<String, dynamic> response) =>
  (response['items'] as List).map((row) => Map<String, dynamic>.from(row as Map)).toList();

String communityPostMessage(String id) => 'engibridge:post:$id';
String? communityPostMessageId(String body) => RegExp(r'^engibridge:post:([a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12})$').firstMatch(body)?.group(1);
