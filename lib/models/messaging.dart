import '../services/auth_session.dart';
import 'profile_identity.dart';

String _string(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String) throw FormatException('Invalid messaging field: $key');
  return value;
}

DateTime _date(Map<String, dynamic> json, String key) =>
    DateTime.parse(_string(json, key));

int _count(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! int || value < 0) throw FormatException('Invalid messaging field: $key');
  return value;
}

Map<String, dynamic> _object(Object? value) {
  if (value is! Map<String, dynamic>) throw const FormatException('Invalid messaging object');
  return value;
}

class ChatParticipant {
  const ChatParticipant({required this.id, required this.name, this.avatarUrl, this.username = ''});
  final String id, name, username;
  final String? avatarUrl;

  factory ChatParticipant.fromJson(Map<String, dynamic> json) {
    final id = _string(json, 'id');
    final path = json['avatarUrl'];
    return ChatParticipant(id: id, name: _string(json, 'name'),
      username: json['username'] as String? ?? '',
      avatarUrl: path is String && path.startsWith('/profiles/$id/photos/avatar/')
          ? ProfileIdentity.mediaUrl(path) : null);
  }
}

enum ChatMessageType { text, listing }

class SharedListing {
  const SharedListing({required this.id, required this.title, required this.priceIls, this.imagePath});
  final String id, title, priceIls;
  final String? imagePath;

  factory SharedListing.fromJson(Map<String, dynamic> json) {
    final id = _string(json, 'id');
    final path = json['imageUrl'];
    return SharedListing(
      id: id, title: _string(json, 'title'), priceIls: _string(json, 'priceIls'),
      imagePath: path is String && AuthApi.isListingImagePath(path, privateView: false)
          && path.startsWith('/marketplace/$id/images/') ? path : null,
    );
  }
}

class ChatMessage {
  const ChatMessage({
    required this.id, required this.conversationId, required this.senderId,
    required this.clientMessageId, required this.type, required this.body,
    required this.createdAt, this.readAt, this.listing,
  });
  final String id, conversationId, senderId, clientMessageId, body;
  final ChatMessageType type;
  final DateTime createdAt;
  final DateTime? readAt;
  final SharedListing? listing;

  bool isMine(String viewerId) => senderId == viewerId;

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final type = switch (json['type']) {
      'TEXT' => ChatMessageType.text,
      'LISTING' => ChatMessageType.listing,
      _ => throw const FormatException('Unknown message type'),
    };
    return ChatMessage(
      id: _string(json, 'id'), conversationId: _string(json, 'conversationId'),
      senderId: _string(json, 'senderId'), clientMessageId: _string(json, 'clientMessageId'),
      type: type, body: _string(json, 'body'), createdAt: _date(json, 'createdAt'),
      readAt: json['readAt'] == null ? null : _date(json, 'readAt'),
      listing: type == ChatMessageType.listing && json['listing'] != null
          ? SharedListing.fromJson(_object(json['listing'])) : null,
    );
  }
}

class ChatConversation {
  const ChatConversation({
    required this.id, required this.participantOne, required this.participantTwo,
    required this.createdAt, required this.updatedAt, this.lastMessage,
    this.unreadCount = 0,
  });
  final String id;
  final ChatParticipant participantOne, participantTwo;
  final DateTime createdAt, updatedAt;
  final ChatMessage? lastMessage;
  final int unreadCount;

  ChatParticipant otherParticipant(String viewerId) {
    if (participantOne.id == viewerId) return participantTwo;
    if (participantTwo.id == viewerId) return participantOne;
    throw const FormatException('Viewer is not a conversation participant');
  }

  factory ChatConversation.fromJson(Map<String, dynamic> json) => ChatConversation(
    id: _string(json, 'id'),
    participantOne: ChatParticipant.fromJson(_object(json['participantOne'])),
    participantTwo: ChatParticipant.fromJson(_object(json['participantTwo'])),
    createdAt: _date(json, 'createdAt'), updatedAt: _date(json, 'updatedAt'),
    lastMessage: json['lastMessage'] == null ? null : ChatMessage.fromJson(_object(json['lastMessage'])),
    unreadCount: json.containsKey('unreadCount') ? _count(json, 'unreadCount') : 0,
  );
}

class ChatPage<T> {
  const ChatPage({required this.items, required this.hasMore, this.nextCursor});
  final List<T> items;
  final bool hasMore;
  final String? nextCursor;

  factory ChatPage.fromJson(Map<String, dynamic> json, String key,
      T Function(Map<String, dynamic>) parse) {
    final rows = json[key];
    final more = json['hasMore'];
    final cursor = json['nextCursor'];
    if (rows is! List || more is! bool ||
        (more && (cursor is! String || cursor.isEmpty)) ||
        (!more && cursor != null)) {
      throw const FormatException('Invalid messaging page');
    }
    return ChatPage(
      items: List<T>.unmodifiable(rows.map((row) => parse(_object(row)))),
      hasMore: more, nextCursor: cursor as String?,
    );
  }
}

String? sharedProjectMessageId(String body) => RegExp(
  r'^engibridge:project:([a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12})$'
).firstMatch(body)?.group(1);
