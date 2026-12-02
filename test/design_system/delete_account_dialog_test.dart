import 'package:engibridge/widgets/delete_account_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('deletion requires password and exact confirmation', (tester) async {
    String? result;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(
      builder: (context) => TextButton(
        onPressed: () async {
          result = await confirmAccountDeletion(context, email: 'target@example.com', administrative: true);
        },
        child: const Text('Open'),
      ),
    ))));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final button = find.byKey(const ValueKey('delete-confirm-button'));
    expect(find.text('target@example.com'), findsOneWidget);
    expect(find.text('Your owner password'), findsOneWidget);
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await tester.enterText(find.byKey(const ValueKey('delete-current-password')), 'Example123');
    await tester.enterText(find.byKey(const ValueKey('delete-confirmation')), 'delete');
    await tester.pump();
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await tester.enterText(find.byKey(const ValueKey('delete-confirmation')), 'DELETE');
    await tester.pump();
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(result, 'Example123');
  });
}
