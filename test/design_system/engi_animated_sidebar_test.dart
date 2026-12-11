import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/design_tokens.dart';
import 'package:engibridge/design_system/widgets/engi_animated_sidebar.dart';

void main() {
  testWidgets('sidebar switches directly to the final width without clipped intermediate layouts', (tester) async {
    const key = ValueKey('animated-sidebar');
    Future<void> mount(bool collapsed, {bool reduced = false}) async {
      await tester.pumpWidget(MaterialApp(home: MediaQuery(
        data: MediaQueryData.fromView(tester.view).copyWith(disableAnimations: reduced),
        child: Scaffold(body: Row(children: [
          EngiAnimatedSidebar(key: key, collapsed: collapsed,
            child: Row(children: [
              const Icon(Icons.home),
              if (!collapsed) const Expanded(child: Text('Workspace navigation')),
            ])),
          const Expanded(child: SizedBox.expand()),
        ])),
      )));
    }
    await mount(false);
    expect(tester.getSize(find.byKey(key)).width, EngiSidebar.width);
    await mount(true);
    expect(tester.getSize(find.byKey(key)).width, EngiAnimatedSidebar.compactWidth);
    expect(find.text('Workspace navigation'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(key)).width, EngiAnimatedSidebar.compactWidth);
    await mount(false);
    expect(tester.getSize(find.byKey(key)).width, EngiSidebar.width);
    expect(find.text('Workspace navigation'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(key)).width, EngiSidebar.width);
    await mount(true, reduced: true);
    await tester.pump();
    expect(tester.getSize(find.byKey(key)).width, EngiAnimatedSidebar.compactWidth);
    expect(tester.takeException(), isNull);
  });
}
