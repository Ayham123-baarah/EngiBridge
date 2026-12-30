import 'package:engibridge/design_system/widgets/engi_global_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('global header routes search and account actions and displays badges',
      (tester) async {
    final controller = TextEditingController();
    final unread = ValueNotifier(3);
    final invitations = ValueNotifier(2);
    String? query;
    GlobalAccountAction? action;
    var messagesOpened = false;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: EngiGlobalHeader(
      controller: controller, onSearch: (value) => query = value,
      onMessages: () => messagesOpened = true,
      onNotifications: () {}, onAccount: (value) => action = value,
      name: 'Test Member', username: 'test.member', unread: unread,
      invitations: invitations, admin: true,
    ))));
    expect(find.text('3'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    controller.text = '@test';
    await tester.tap(find.byKey(const ValueKey('global-search')));
    expect(query, '@test');
    await tester.tap(find.byTooltip('Messages (3 unread or pending)'));
    expect(messagesOpened, isTrue);
    await tester.tap(find.byKey(const ValueKey('global-account-menu')));
    await tester.pumpAndSettle();
    expect(find.text('Administration'), findsOneWidget);
    await tester.tap(find.text('My projects'));
    await tester.pumpAndSettle();
    expect(action, GlobalAccountAction.projects);
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
    unread.dispose();
    invitations.dispose();
  });

  testWidgets('compact header fits a narrow screen and hides admin for members',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = TextEditingController();
    final unread = ValueNotifier(0);
    final invitations = ValueNotifier(0);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: EngiGlobalHeader(
      compact: true, controller: controller, onSearch: (_) {},
      onMessages: () {}, onNotifications: () {},
      onAccount: (_) {}, name: 'Member', unread: unread, invitations: invitations,
    ))));
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const ValueKey('global-account-menu')));
    await tester.pumpAndSettle();
    expect(find.text('Administration'), findsNothing);
    expect(find.text('My profile'), findsOneWidget);
    final items = tester.widgetList<PopupMenuItem<GlobalAccountAction>>(find.byType(PopupMenuItem<GlobalAccountAction>));
    expect(items.where((item) => item.enabled && item.value == GlobalAccountAction.profile), hasLength(1));
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
    unread.dispose();
    invitations.dispose();
  });
  testWidgets('desktop header aligns search and utility controls without redundant page titles', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = TextEditingController();
    final unread = ValueNotifier(0);
    final invitations = ValueNotifier(0);
    var searched = false;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: EngiGlobalHeader(
      controller: controller, onSearch: (_) => searched = true,
      onMessages: () {}, onNotifications: () {}, onAccount: (_) {},
      name: 'Member', unread: unread, invitations: invitations,
    ))));
    expect(find.text('Marketplace'), findsNothing);
    expect(find.text('Home'), findsNothing);
    final search = find.byKey(const ValueKey('global-search'));
    final message = find.byTooltip('Messages');
    final bell = find.byTooltip('Notifications');
    expect(tester.getCenter(search).dy, closeTo(tester.getCenter(message).dy, 1));
    expect(tester.getCenter(search).dy, closeTo(tester.getCenter(bell).dy, 1));
    expect(tester.getSize(find.ancestor(of: search, matching: find.byType(SizedBox)).first).height, 48);
    await tester.tap(find.byKey(const ValueKey('global-search')));
    expect(searched, isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
    unread.dispose();
    invitations.dispose();
  });

}
