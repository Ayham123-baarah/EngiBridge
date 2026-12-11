import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/screens/workspace_quick_panels.dart';
import 'package:engibridge/models/messaging.dart';
import 'package:engibridge/services/messaging_repository.dart';

void main() {
  testWidgets('quick panel opens below its anchor without replacing the page', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (context) =>
      TextButton(onPressed: () => showWorkspacePanel<void>(context,
        const Center(child: Text('Quick panel')),
        anchor: const Rect.fromLTWH(900, 12, 44, 44)),
        child: const Text('Open panel'))))));
    await tester.tap(find.text('Open panel'));
    await tester.pumpAndSettle();
    expect(find.text('Quick panel'), findsOneWidget);
    expect(find.text('Open panel'), findsOneWidget);
    expect(tester.getCenter(find.text('Quick panel')).dx, closeTo(749, 4));
    expect(tester.takeException(), isNull);
    await tester.tapAt(const Offset(20, 700));
    await tester.pumpAndSettle();
    expect(find.text('Quick panel'), findsNothing);
    expect(find.text('Open panel'), findsOneWidget);
  });
  testWidgets('message panel fits short lists and scrolls long lists', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repo = _InboxRepository(1);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (context) =>
      TextButton(onPressed: () => showWorkspacePanel<Object>(context,
        WorkspaceMessagesPanel(repository: repo, viewerId: 'viewer'),
        anchor: const Rect.fromLTWH(900, 12, 44, 44)), child: const Text('Open panel'))))));
    await tester.tap(find.text('Open panel'));
    await tester.pumpAndSettle();
    final dialog = find.byType(Dialog);
    final smallHeight = tester.getSize(find.byType(WorkspaceMessagesPanel)).height;
    expect(smallHeight, lessThan(360));
    final panelRoute = ModalRoute.of(tester.element(find.byType(WorkspaceMessagesPanel)));
    expect(panelRoute?.barrierColor, Colors.transparent);
    expect(find.text('Member 0'), findsOneWidget);
    expect(find.text('Open Messenger'), findsOneWidget);
    await tester.tap(find.byTooltip('Close messages'));
    await tester.pumpAndSettle();
    repo.count = 25;
    await tester.tap(find.text('Open panel'));
    await tester.pumpAndSettle();
    expect(dialog, findsOneWidget);
    final largeHeight = tester.getSize(find.byType(WorkspaceMessagesPanel)).height;
    expect(largeHeight, greaterThan(smallHeight));
    expect(largeHeight, lessThanOrEqualTo(510));
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.text('Open Messenger'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

}

class _InboxRepository extends MessagingRepository {
  _InboxRepository(this.count);
  int count;

  @override
  Future<ChatPage<ChatConversation>> inbox({int limit = 30, String? before}) async {
    final now = DateTime(2026, 12, 11);
    return ChatPage(items: [
      for (var i = 0; i < count; i++)
        ChatConversation(id: 'chat-$i',
          participantOne: const ChatParticipant(id: 'viewer', name: 'Viewer'),
          participantTwo: ChatParticipant(id: 'member-$i', name: 'Member $i'),
          createdAt: now, updatedAt: now),
    ], hasMore: false);
  }
}
