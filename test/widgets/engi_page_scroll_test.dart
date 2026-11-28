import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/widgets/engi_page_scroll.dart';

void main() {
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
