import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/widgets/engi_page_scroll.dart';

void main() {
  testWidgets('back to top restores scroll position without moving scrollbar', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: EngiPageScroll(
      showBackToTop: true, child: SizedBox(height: 2200),
    ))));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Back to top'), findsNothing);
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Back to top'), findsOneWidget);
    await tester.tap(find.byTooltip('Back to top'));
    await tester.pumpAndSettle();
    expect(tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels, 0);
    expect(find.byTooltip('Back to top'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('page scrollbar reaches the viewport edge while content stays centered', (tester) async {
    tester.view.physicalSize = const Size(1400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Row(children: [
      SizedBox(width: 220),
      Expanded(child: EngiPageScroll(maxWidth: 600, child: SizedBox(key: ValueKey('content'), height: 1600))),
    ]))));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(Scrollbar)).right, 1400);
    expect(tester.getSize(find.byKey(const ValueKey('content'))).width, 600);
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byKey(const ValueKey('content'))).dy, lessThan(0));
    expect(tester.takeException(), isNull);
  });
}
