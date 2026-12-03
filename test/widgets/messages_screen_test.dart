import 'package:engibridge/design_system/engi_theme.dart';
import 'package:engibridge/models/messaging.dart';
import 'package:engibridge/screens/messages_screen.dart';
import 'package:engibridge/services/auth_session.dart';
import 'package:engibridge/services/messaging_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime.utc(2026, 12, 2, 12);
const _viewer = 'viewer';
const _other = 'other';
const _chatId = 'chat';

ChatMessage _message(String id, String sender, String body, {DateTime? readAt}) =>
    ChatMessage(id: id, conversationId: _chatId, senderId: sender,
      clientMessageId: id, type: ChatMessageType.text, body: body,
      createdAt: _now, readAt: readAt);

class _FakeRepository extends MessagingRepository {
  final messages = <ChatMessage>[_message('incoming', _other, 'Hello engineer')];
  final sentKeys = <String>[];
  final acknowledged = <String>[];
  bool failNextSend = false;
  final searchedNames = <String>[];
  int inboxCalls = 0, historyCalls = 0;
  bool blocked = false;
  static const listing = SharedListing(id: 'listing', title: 'ESP32 test board', priceIls: '35');
  final submittedReports = <String>[];

  ChatConversation get chat => ChatConversation(
    id: _chatId, participantOne: const ChatParticipant(id: _viewer, name: 'Me'),
    participantTwo: const ChatParticipant(id: _other, name: 'Ahmad'),
    createdAt: _now, updatedAt: _now,
    lastMessage: messages.firstOrNull,
    unreadCount: messages.where((m) => !m.isMine(_viewer) && m.readAt == null).length,
  );

  @override
  Future<List<ChatParticipant>> searchRecipients(String query) async {
    searchedNames.add(query);
    return (query == 'A' || query == 'Ah') ? [const ChatParticipant(id: _other, name: 'Ahmad')] : [];
  }

  @override
  Future<({bool blocked, bool blockedByMe})> safety(String id) async =>
      (blocked: blocked, blockedByMe: blocked);

  @override
  Future<({bool blocked, bool blockedByMe})> setBlock(String id, bool value) async {
    blocked = value;
    return (blocked: blocked, blockedByMe: blocked);
  }

  @override
  Future<bool> report(String id, String reason, String detail) async {
    submittedReports.add(reason);
    return true;
  }

  @override
  Future<List<SharedListing>> shareableListings(String query) async => [listing];

  @override
  Future<ChatMessage> shareListing(String id, {required String clientMessageId,
    required String listingId, String body = ''}) async {
    sentKeys.add(clientMessageId);
    final result = ChatMessage(id: clientMessageId, conversationId: id,
      senderId: _viewer, clientMessageId: clientMessageId, type: ChatMessageType.listing,
      body: body, createdAt: _now, listing: listing);
    messages.insert(0, result);
    return result;
  }

  @override
  Future<ChatConversation> open(String recipientId) async => chat;

  @override
  Future<ChatPage<ChatConversation>> inbox({int limit = 30, String? before}) async {
    inboxCalls++;
    return ChatPage(items: [chat], hasMore: false);
  }

  @override
  Future<ChatPage<ChatMessage>> history(String id, {int limit = 30, String? before}) async {
    historyCalls++;
    return ChatPage(items: List.of(messages), hasMore: false);
  }

  @override
  Future<ChatMessage> sendText(String id, {required String clientMessageId, required String body}) async {
    sentKeys.add(clientMessageId);
    if (failNextSend) {
      failNextSend = false;
      throw const AuthApiException('Temporary failure');
    }
    final result = _message(clientMessageId, _viewer, body);
    messages.insert(0, result);
    return result;
  }

  @override
  Future<int> markRead(String id, List<String> messageIds) async {
    acknowledged.addAll(messageIds);
    for (var i = 0; i < messages.length; i++) {
      final m = messages[i];
      if (messageIds.contains(m.id) && !m.isMine(_viewer)) {
        messages[i] = _message(m.id, m.senderId, m.body, readAt: _now);
      }
    }
    return messageIds.length;
  }
}

Future<void> _mount(WidgetTester tester, _FakeRepository repo, {double width = 1000, ValueChanged<String>? onOpenListing}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 700);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(theme: EngiTheme.light,
    home: Scaffold(body: MessagesScreen(viewerId: _viewer, repository: repo, onOpenListing: onOpenListing))));
  await tester.pumpAndSettle();
}

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.text('Ahmad').first);
  await tester.pumpAndSettle();
}

Finder _iconButton(String tooltip) => find.byWidgetPredicate(
  (widget) => widget is IconButton && widget.tooltip == tooltip,
  description: 'IconButton with tooltip "$tooltip"',
);

void main() {
  testWidgets('loads the inbox, opens a conversation and sends through the repository', (tester) async {
    final repo = _FakeRepository();
    await _mount(tester, repo);
    expect(find.text('Choose a conversation'), findsOneWidget);
    await _open(tester);
    expect(find.text('Hello engineer'), findsWidgets);
    expect(repo.acknowledged, ['incoming']);
    final send = _iconButton('Send message');
    expect(tester.widget<IconButton>(send).onPressed, isNull);
    await tester.enterText(find.byKey(const ValueKey('chat-draft')), 'Test message');
    await tester.pump();
    expect(tester.widget<IconButton>(send).onPressed, isNotNull);
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(repo.sentKeys, hasLength(1));
    expect(repo.messages.first.body, 'Test message');
    expect(find.text('Test message'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed sends preserve the draft and reuse the same id on retry', (tester) async {
    final repo = _FakeRepository()..failNextSend = true;
    await _mount(tester, repo);
    await _open(tester);
    final send = _iconButton('Send message');
    expect(tester.widget<IconButton>(send).onPressed, isNull);
    await tester.enterText(find.byKey(const ValueKey('chat-draft')), 'Retry me');
    await tester.pump();
    expect(tester.widget<IconButton>(send).onPressed, isNotNull);
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(find.text('Temporary failure'), findsOneWidget);
    expect(repo.sentKeys, hasLength(1));
    final retry = _iconButton('Retry message');
    expect(tester.widget<IconButton>(retry).onPressed, isNotNull);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(repo.sentKeys, hasLength(2));
    expect(repo.sentKeys.first, repo.sentKeys.last);
    expect(repo.messages.where((m) => m.body == 'Retry me'), hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('narrow chat supports back navigation and automatic visible read acknowledgement', (tester) async {
    final repo = _FakeRepository();
    await _mount(tester, repo, width: 390);
    await _open(tester);
    expect(find.byTooltip('Back to messages'), findsOneWidget);
    expect(repo.acknowledged, ['incoming']);
    await tester.tap(find.byTooltip('Back to messages'));
    await tester.pumpAndSettle();
    expect(find.text('Messages'), findsOneWidget);
    expect(repo.chat.unreadCount, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('starts a conversation through member search', (tester) async {
    final repo = _FakeRepository();
    await _mount(tester, repo);
    await tester.tap(find.text('New Message'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('recipient-query')), 'Ah');
    await tester.pump();
    await tester.tap(find.byTooltip('Search members'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Ahmad')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('chat-draft')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('member search debounces typing and cancels when cleared or closed', (tester) async {
    final repo = _FakeRepository();
    await _mount(tester, repo);
    await tester.tap(find.text('New Message'));
    await tester.pumpAndSettle();
    final field = find.byKey(const ValueKey('recipient-query'));
    await tester.enterText(field, 'A');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(repo.searchedNames, ['A']);
    await tester.enterText(field, 'Ax');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.enterText(field, 'Ah');
    await tester.pump(const Duration(milliseconds: 349));
    expect(repo.searchedNames, ['A']);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pumpAndSettle();
    expect(repo.searchedNames, ['A', 'Ah']);
    expect(find.descendant(of: find.byType(AlertDialog), matching: find.text('Ahmad')), findsOneWidget);
    await tester.enterText(field, 'Ab');
    await tester.pump();
    await tester.tap(_iconButton('Clear member search'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(repo.searchedNames, ['A', 'Ah']);
    await tester.enterText(field, 'Ac');
    await tester.pump();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 400));
    expect(repo.searchedNames, ['A', 'Ah']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('automatically refreshes inbox and open history without losing the draft', (tester) async {
    final repo = _FakeRepository();
    await _mount(tester, repo);
    await _open(tester);
    final draft = find.byKey(const ValueKey('chat-draft'));
    await tester.enterText(draft, 'Unsent draft');
    await tester.pump();
    repo.messages.insert(0, _message('new-incoming', _other, 'New incoming message'));
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(repo.inboxCalls, greaterThan(1));
    expect(repo.historyCalls, greaterThan(1));
    expect(find.text('New incoming message'), findsWidgets);
    expect(tester.widget<TextField>(draft).controller!.text, 'Unsent draft');
    expect(repo.acknowledged, containsAll(['incoming', 'new-incoming']));
    final calls = (repo.inboxCalls, repo.historyCalls);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 8));
    expect((repo.inboxCalls, repo.historyCalls), calls);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Enter sends the draft and Shift+Enter does not send', (tester) async {
    final repo = _FakeRepository();
    await _mount(tester, repo);
    await _open(tester);
    await tester.enterText(find.byKey(const ValueKey('chat-draft')), 'Keyboard message');
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(repo.sentKeys, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(repo.sentKeys, hasLength(1));
    expect(repo.messages.first.body, 'Keyboard message');
  });

  testWidgets('automatic acknowledgement excludes offscreen and outgoing messages', (tester) async {
    final repo = _FakeRepository();
    repo.messages
      ..clear()
      ..addAll([
        _message('own', _viewer, 'My message'),
        for (var i = 0; i < 30; i++)
          _message('incoming-$i', _other, 'Incoming message $i'),
      ]);
    await _mount(tester, repo);
    expect(repo.acknowledged, isEmpty);
    await _open(tester);
    expect(repo.acknowledged, contains('incoming-0'));
    expect(repo.acknowledged, isNot(contains('incoming-29')));
    expect(repo.acknowledged, isNot(contains('own')));
    expect(tester.takeException(), isNull);
  });

  testWidgets('shares a marketplace card without requiring a caption and opens its listing', (tester) async {
    final repo = _FakeRepository();
    final opened = <String>[];
    await _mount(tester, repo, onOpenListing: opened.add);
    await _open(tester);
    await tester.tap(_iconButton('Share listing'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('ESP32 test board')));
    await tester.pumpAndSettle();
    expect(tester.widget<IconButton>(_iconButton('Send message')).onPressed, isNotNull);
    await tester.tap(_iconButton('Send message'));
    await tester.pumpAndSettle();
    expect(repo.messages.first.type, ChatMessageType.listing);
    expect(repo.messages.first.listing?.id, 'listing');
    expect(repo.messages.first.body, '');
    expect(find.text('ESP32 test board'), findsWidgets);
    expect(find.text('₪35'), findsOneWidget);
    expect(find.text('View listing'), findsOneWidget);
    await tester.tap(find.text('View listing'));
    await tester.pumpAndSettle();
    expect(opened, ['listing']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('block and unblock disable the composer, report submits selected reason', (tester) async {
    final repo = _FakeRepository();
    await _mount(tester, repo);
    await _open(tester);
    await tester.tap(find.byTooltip('Conversation options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Block member'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Block'));
    await tester.pumpAndSettle();
    expect(repo.blocked, isTrue);
    expect(find.byKey(const ValueKey('chat-draft')), findsNothing);
    expect(_iconButton('Share listing'), findsNothing);
    await tester.tap(find.text('Unblock member'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unblock'));
    await tester.pumpAndSettle();
    expect(repo.blocked, isFalse);
    expect(find.byKey(const ValueKey('chat-draft')), findsOneWidget);
    await tester.tap(find.byTooltip('Conversation options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Report member'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit report'));
    await tester.pumpAndSettle();
    expect(repo.submittedReports, ['SPAM']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unfocused visible chat receives messages without acknowledging until focused', (tester) async {
    final repo = _FakeRepository();
    await _mount(tester, repo);
    await _open(tester);
    expect(repo.acknowledged, ['incoming']);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    addTearDown(() => tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed));
    repo.messages.insert(0, _message('unfocused', _other, 'Unfocused incoming'));
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('Unfocused incoming'), findsWidgets);
    expect(repo.acknowledged, isNot(contains('unfocused')));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(repo.acknowledged, contains('unfocused'));
  });
}
