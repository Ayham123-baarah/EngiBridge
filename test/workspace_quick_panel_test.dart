import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/screens/workspace_quick_panels.dart';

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
}
