import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/widgets/engi_recent_products_slider.dart';

void main() {
  testWidgets('wide recent row shows four cards and moves manually', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: EngiRecentProductsSlider(
      header: const Text('Recently added'),
      cards: List.generate(6, (i) => Center(child: Text('Product $i'))),
    ))));
    expect(find.text('Product 0'), findsOneWidget);
    expect(find.text('Product 3'), findsOneWidget);
    expect(find.text('Product 4'), findsNothing);
    await tester.tap(find.byTooltip('Next recent products'));
    await tester.pumpAndSettle();
    expect(find.text('Product 4'), findsOneWidget);
    expect(find.text('Product 5'), findsOneWidget);
    expect(tester.widget<IconButton>(find.byWidgetPredicate((widget) =>
      widget is IconButton && widget.tooltip == 'Next recent products')).onPressed, isNull);
    await tester.tap(find.byTooltip('Previous recent products'));
    await tester.pumpAndSettle();
    expect(find.text('Product 0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
