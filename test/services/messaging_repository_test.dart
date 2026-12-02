import 'dart:async';
import 'dart:convert';

import 'package:engibridge/models/messaging.dart';
import 'package:engibridge/services/auth_session.dart';
import 'package:engibridge/services/messaging_repository.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const a = 'ada0e5be-a10e-4a51-9dc9-f6c1ce12a861';
const b = 'b5e8ef02-5fc7-4b9d-9808-833c9454cb81';
const cid = 'a6e6355b-c3a7-48c9-86e0-7ea57c6965d5';
const now = '2026-12-02T12:00:00.000Z';

Map<String, dynamic> message({String type = 'TEXT', Object? listing}) => {
  'id': a, 'conversationId': cid, 'senderId': b, 'clientMessageId': b,
  'type': type, 'body': 'مرحبا', 'createdAt': now, 'readAt': null,
  if (type == 'LISTING') 'listing': listing,
};
Map<String, dynamic> conversation() => {
  'id': cid, 'participantOne': {'id': a, 'name': 'A'},
  'participantTwo': {'id': b, 'name': 'B'}, 'createdAt': now, 'updatedAt': now,
};

http.Response jsonResponse(Map<String, dynamic> data, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(data)), status,
      headers: {'content-type': 'application/json'});

Map<String, dynamic> loginResponse(String id) => {
  'accessToken': 'token-$id', 'user': {
    'id': id, 'name': 'Student', 'email': '$id@example.com', 'role': 'USER',
  },
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('parses participants and rejects an unrelated viewer', () {
    final chat = ChatConversation.fromJson(conversation());
    expect(chat.otherParticipant(a).id, b);
    expect(chat.otherParticipant(b).id, a);
    expect(() => chat.otherParticipant(cid), throwsFormatException);
  });

  test('accepts only a versioned public avatar owned by the participant', () {
    final path = '/profiles/$a/photos/avatar/$b';
    final participant = ChatParticipant.fromJson({'id': a, 'name': 'A', 'avatarUrl': path});
    expect(Uri.parse(participant.avatarUrl!).path, path);
    expect(ChatParticipant.fromJson({'id': a, 'name': 'A', 'avatarUrl': '/profiles/$b/photos/avatar/$a'}).avatarUrl, isNull);
    expect(ChatParticipant.fromJson({'id': a, 'name': 'A', 'avatarUrl': 'https://example.com/avatar'}).avatarUrl, isNull);
  });

  test('parses text, unavailable listings and restricts shared image paths', () {
    expect(ChatMessage.fromJson(message()).body, 'مرحبا');
    expect(ChatMessage.fromJson(message(type: 'LISTING')).listing, isNull);
    final card = {'id': cid, 'title': 'ESP32', 'priceIls': '35',
      'imageUrl': '/marketplace/$cid/images/$a.webp'};
    expect(ChatMessage.fromJson(message(type: 'LISTING', listing: card)).listing?.imagePath,
      card['imageUrl']);
    card['imageUrl'] = '/marketplace/$cid/private-images/$a.webp';
    expect(SharedListing.fromJson(card).imagePath, isNull);
  });

  test('validates pagination and creates UUID v4 keys', () {
    final page = ChatPage<ChatMessage>.fromJson({
      'messages': [message()], 'hasMore': true, 'nextCursor': a,
    }, 'messages', ChatMessage.fromJson);
    expect(page.items.single.id, a);
    expect(page.nextCursor, a);
    expect(() => ChatPage<ChatMessage>.fromJson({
      'messages': [], 'hasMore': true, 'nextCursor': null,
    }, 'messages', ChatMessage.fromJson), throwsFormatException);
    final keys = List.generate(20, (_) => newClientMessageId());
    expect(keys.toSet().length, 20);
    expect(keys.every((key) => RegExp(r'^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$').hasMatch(key)), isTrue);
  });

  test('repository wraps all eight authenticated routes and retains retry keys', () async {
    final sent = <Map<String, dynamic>>[];
    final api = AuthApi(client: MockClient((request) async {
      if (request.url.path == '/auth/login') return jsonResponse(loginResponse(a));
      expect(request.headers['Authorization'], 'Bearer token-$a');
      switch (request.url.path) {
        case '/messaging/conversations':
          if (request.method == 'POST') {
            expect(jsonDecode(request.body), {'recipientId': b});
            return jsonResponse(conversation());
          }
          expect(request.url.queryParameters, {'limit': '30'});
          return jsonResponse({
            'conversations': [conversation()], 'hasMore': false, 'nextCursor': null,
          });
        case '/messaging/conversations/$cid':
          expect(request.method, 'GET');
          return jsonResponse(conversation());
        case '/messaging/conversations/$cid/messages':
          if (request.method == 'GET') {
            expect(request.url.queryParameters, {'limit': '30', 'before': a});
            return jsonResponse({'messages': [message()], 'hasMore': false, 'nextCursor': null});
          }
          sent.add(jsonDecode(request.body) as Map<String, dynamic>);
          return jsonResponse(message());
        case '/messaging/conversations/$cid/share-listing':
          expect(jsonDecode(request.body), containsPair('listingId', b));
          return jsonResponse(message(type: 'LISTING'));
        case '/messaging/conversations/$cid/read':
          expect(jsonDecode(request.body), {'messageIds': [a]});
          return jsonResponse({'updatedCount': 1});
        case '/messaging/conversations/unread-count':
          return jsonResponse({'unreadCount': 2});
        default:
          throw StateError('Unexpected route: ${request.url.path}');
      }
    }));
    final session = AuthSession(api: api);
    addTearDown(session.dispose);
    await session.login('a@example.com', 'Password123');
    final repository = MessagingRepository(session: session);
    expect((await repository.open(b)).id, cid);
    expect((await repository.getConversation(cid)).id, cid);
    expect((await repository.inbox()).items.single.id, cid);
    expect((await repository.history(cid, before: a)).items.single.body, 'مرحبا');
    final key = newClientMessageId();
    await repository.sendText(cid, clientMessageId: key, body: 'Hello');
    await repository.sendText(cid, clientMessageId: key, body: 'Hello');
    expect(sent, [{'clientMessageId': key, 'body': 'Hello'}, {'clientMessageId': key, 'body': 'Hello'}]);
    expect((await repository.shareListing(cid, clientMessageId: newClientMessageId(), listingId: b)).type, ChatMessageType.listing);
    expect(await repository.markRead(cid, [a]), 1);
    expect(await repository.unreadCount(), 2);
  });

  test('discards a private response arriving after account switch', () async {
    final pending = Completer<http.Response>();
    final started = Completer<void>();
    final api = AuthApi(client: MockClient((request) async {
      if (request.url.path == '/auth/login') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        return jsonResponse(loginResponse(body['email'] == 'a@example.com' ? a : b));
      }
      started.complete();
      return pending.future;
    }));
    final session = AuthSession(api: api);
    addTearDown(session.dispose);
    await session.login('a@example.com', 'Password123');
    final request = MessagingRepository(session: session).getConversation(cid);
    final assertion = expectLater(request, throwsA(isA<AuthApiException>()));
    await started.future;
    await session.signOut(revokeServer: false);
    await session.login('b@example.com', 'Password123');
    pending.complete(jsonResponse(conversation()));
    await assertion;
    expect(session.user?.id, b);
  });
}
