import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/models/messaging.dart';
import 'package:engibridge/screens/recipient_search_dialog.dart';

void main() {
  testWidgets('Find people searches a username and returns the selected member',
      (tester) async {
    final queries = <String>[];
    ChatParticipant? selected;
    const member = ChatParticipant(
      id: 'member-1', name: 'Test Member', username: 'test.member');

    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: Builder(builder: (context) => TextButton(
        onPressed: () async {
          selected = await showDialog<ChatParticipant>(context: context,
            builder: (_) => RecipientSearchDialog.profiles(search: (query) async {
              queries.add(query);
              return [member];
            }));
        },
        child: const Text('Open search'),
      )),
    )));
    await tester.tap(find.text('Open search'));
    await tester.pumpAndSettle();
    expect(find.text('Find people'), findsOneWidget);
    final initialPosition = tester.getTopLeft(find.byKey(const ValueKey('recipient-query')));
    final initialSize = tester.getSize(find.byType(AlertDialog));
    await tester.enterText(find.byKey(const ValueKey('recipient-query')), '@test');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(queries, ['@test']);
    expect(find.text('@test.member'), findsOneWidget);
    expect(tester.getTopLeft(find.byKey(const ValueKey('recipient-query'))), initialPosition);
    expect(tester.getSize(find.byType(AlertDialog)), initialSize);
    await tester.tap(find.text('Test Member'));
    await tester.pumpAndSettle();
    expect(selected?.id, member.id);
  });

  testWidgets('Find people shows an empty search result', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: RecipientSearchDialog.profiles(search: (_) async => []),
    )));
    await tester.enterText(find.byKey(const ValueKey('recipient-query')), 'unknown');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('No matching members.'), findsOneWidget);
  });
}
