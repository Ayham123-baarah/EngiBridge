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
    var peopleOpened = false;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: EngiGlobalHeader(
      controller: controller, onSearch: (value) => query = value,
      onPeople: () => peopleOpened = true, onMessages: () {},
      onNotifications: () {}, onAccount: (value) => action = value,
      name: 'Test Member', username: 'test.member', unread: unread,
      invitations: invitations, admin: true,
    ))));
    expect(find.text('3'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('global-search')), '@test');
    await tester.tap(find.byTooltip('Submit global search'));
    expect(query, '@test');
    await tester.tap(find.byTooltip('Find people'));
    expect(peopleOpened, isTrue);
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
      onPeople: () {}, onMessages: () {}, onNotifications: () {},
      onAccount: (_) {}, name: 'Member', unread: unread, invitations: invitations,
    ))));
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const ValueKey('global-account-menu')));
    await tester.pumpAndSettle();
    expect(find.text('Administration'), findsNothing);
    expect(find.text('My profile'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
    unread.dispose();
    invitations.dispose();
  });
}
