import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/screens/community_activity_panel.dart';

void main() {
  testWidgets('system decisions display without a member and open their target', (tester) async {
    Map<String,dynamic>? opened;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:CommunityActivityTile(
      item:{'id':'decision:1','kind':'PROJECT_APPROVED','author':null,'projectId':'p',
        'preview':'CNC project','unread':true,'createdAt':'2026-12-14T12:00:00Z'},
      onOpen:(row) async { opened=row; },
    ))));
    expect(find.text('Your project was approved'),findsOneWidget);
    expect(find.text('CNC project'),findsOneWidget);
    await tester.tap(find.text('Your project was approved'));
    await tester.pumpAndSettle();
    expect(opened?['projectId'],'p');
  });
  testWidgets('read informational notification does not pretend to navigate', (tester) async {
    var opens = 0;
    Widget tile(bool unread) => MaterialApp(home: Scaffold(body: CommunityActivityTile(
      item: {'id':'report:1', 'kind':'REPORT_DISMISSED', 'unread':unread},
      onOpen: (_) async { opens++; },
    )));
    await tester.pumpWidget(tile(true));
    await tester.tap(find.text('Your report was dismissed'));
    expect(opens, 1);
    await tester.pumpWidget(tile(false));
    expect(find.byIcon(Icons.chevron_right), findsNothing);
    expect(tester.widget<ListTile>(find.byType(ListTile)).onTap, isNull);
  });
}
