import 'sound_service.dart';
import 'dart:math';

import '../models/messaging.dart';
import 'auth_session.dart';

/// Generate once per logical send. Reuse the same ID when retrying a send.
String newClientMessageId() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// Uses the existing authenticated HTTP client. No private message caching.
class MessagingRepository {
  MessagingRepository({AuthSession? session}) : _session = session ?? authSession;
  final AuthSession _session;
  static const _root = '/messaging/conversations';

  String _chat(String id) => '$_root/${Uri.encodeComponent(id)}';

  String _page(String path, int limit, String? before) {
    if (limit < 1 || limit > 100) throw ArgumentError.value(limit, 'limit');
    return Uri(path: path, queryParameters: {
      'limit': '$limit',
      'before': ?before,
    }).toString();
  }

  Future<List<ChatParticipant>> searchRecipients(String query) async {
    final path = Uri(path: '$_root/recipients', queryParameters: {'q': query.trim()}).toString();
    final result = await _session.authorizedRequest('GET', path);
    final rows = result['items'];
    if (rows is! List) throw const FormatException('Invalid recipient search response');
    return List<ChatParticipant>.unmodifiable(rows.map((row) =>
      ChatParticipant.fromJson(Map<String, dynamic>.from(row as Map))));
  }

  Future<ChatConversation> open(String recipientId) async =>
      ChatConversation.fromJson(await _session.authorizedRequest('POST', _root,
        body: {'recipientId': recipientId}));

  Future<ChatConversation> getConversation(String id) async =>
      ChatConversation.fromJson(await _session.authorizedRequest('GET', _chat(id)));

  Future<ChatPage<ChatConversation>> inbox({int limit = 30, String? before}) async =>
      ChatPage<ChatConversation>.fromJson(
        await _session.authorizedRequest('GET', _page(_root, limit, before)),
        'conversations', ChatConversation.fromJson);

  Future<ChatPage<ChatMessage>> history(String id, {int limit = 30, String? before}) async =>
      ChatPage<ChatMessage>.fromJson(
        await _session.authorizedRequest('GET', _page('${_chat(id)}/messages', limit, before)),
        'messages', ChatMessage.fromJson);

  Future<ChatMessage> sendText(String id, {required String clientMessageId, required String body}) async =>
      soundService.feedback(() async => ChatMessage.fromJson(await _session.authorizedRequest('POST', '${_chat(id)}/messages',
        body: {'clientMessageId': clientMessageId, 'body': body})),EngiSound.send);

  Future<ChatMessage> shareListing(String id, {required String clientMessageId, required String listingId, String body = ''}) async =>
      soundService.feedback(() async => ChatMessage.fromJson(await _session.authorizedRequest('POST', '${_chat(id)}/share-listing',
        body: {'clientMessageId': clientMessageId, 'listingId': listingId, 'body': body})),EngiSound.send);

  Future<({bool blocked, bool blockedByMe})> safety(String id) async {
    final result = await _session.authorizedRequest('GET', '${_chat(id)}/safety');
    return (blocked: result['blocked'] == true, blockedByMe: result['blockedByMe'] == true);
  }

  Future<({bool blocked, bool blockedByMe})> setBlock(String id, bool blocked) async {
    final result = await _session.authorizedRequest('PATCH', '${_chat(id)}/block',
      body: {'blocked': blocked});
    return (blocked: result['blocked'] == true, blockedByMe: result['blockedByMe'] == true);
  }

  Future<bool> report(String id, String reason, String detail) async {
    final response = await _session.authorizedRequest('POST', '${_chat(id)}/report',
      body: {'reason': reason, 'detail': detail});
    return response['resolvedAt'] == null;
  }

  Future<List<SharedListing>> shareableListings(String query) async {
    final path = Uri(path: '$_root/shareable-listings', queryParameters: {'q': query.trim()}).toString();
    final response = await _session.authorizedRequest('GET', path);
    return _items(response).map(SharedListing.fromJson).toList(growable: false);
  }

  Future<List<Map<String, dynamic>>> notifications() async =>
      _items(await _session.authorizedRequest('GET', '$_root/notifications'));

  Future<Map<String, dynamic>> reportPage({bool resolved = false, int page = 1}) =>
    _session.authorizedRequest('GET', Uri(path: '$_root/reports', queryParameters: {
      'status': resolved ? 'resolved' : 'pending', 'page': '$page',
    }).toString());
  Future<List<Map<String, dynamic>>> reports() async =>
      _items(await _session.authorizedRequest('GET', '$_root/reports'));

  Future<void> resolveReport(String id) async {
    await _session.authorizedRequest('PATCH', '$_root/reports/${Uri.encodeComponent(id)}/resolve');
  }

  List<Map<String, dynamic>> _items(Map<String, dynamic> response) {
    final rows = response['items'];
    if (rows is! List) throw const FormatException('Invalid response');
    return rows.map((row) => Map<String, dynamic>.from(row as Map)).toList(growable: false);
  }

  Future<int> unreadCount() async {
    final result = await _session.authorizedRequest('GET', '$_root/unread-count');
    return _readCount(result, 'unreadCount');
  }

  Future<int> markRead(String id, List<String> messageIds) async {
    if (messageIds.isEmpty || messageIds.length > 100) {
      throw ArgumentError.value(messageIds.length, 'messageIds length');
    }
    final result = await _session.authorizedRequest('POST', '${_chat(id)}/read',
      body: {'messageIds': messageIds});
    return _readCount(result, 'updatedCount');
  }

  int _readCount(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! int || value < 0) throw const FormatException('Invalid message count');
    return value;
  }
}
