import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/widgets/engi_recent_products_slider.dart';

Future<void> mount(WidgetTester tester, {int count = 12, bool reduced = false, bool controls = false, bool autoplayInitially = true, bool arrows = true}) async {
  tester.view.physicalSize = const Size(1200, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(home: MediaQuery(
    data: MediaQueryData.fromView(tester.view).copyWith(disableAnimations: reduced),
    child: Scaffold(body: EngiRecentProductsSlider(
      header: const Text('Recently added'), showControls: controls, showNavigationArrows: arrows, autoplayInitially: autoplayInitially,
      cards: List.generate(count, (i) => Center(child: Text('Product $i'))),
    )),
  )));
}

Future<void> advance(WidgetTester tester, {bool first = false}) async {
  // Stay on the four-second timer boundaries while allowing the animation
  // to pass (not merely reach) its 500 ms completion threshold.
  await tester.pump(Duration(milliseconds: first ? 4000 : 3350));
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 550));
  await tester.pump();
}

void main() {
  testWidgets('four visible cards autoplay one at a time and loop from twelve to one', (tester) async {
    await mount(tester);
    expect(find.byType(IconButton), findsNothing);
    expect(find.text('Product 0'), findsOneWidget);
    expect(find.text('Product 3'), findsOneWidget);
    expect(find.text('Product 4'), findsNothing);
    await advance(tester, first: true);
    expect(find.text('Product 0'), findsNothing);
    expect(find.text('Product 1'), findsOneWidget);
    expect(find.text('Product 4'), findsOneWidget);
    for (var i = 0; i < 10; i++) {
      await advance(tester);
    }
    expect(find.text('Product 11'), findsOneWidget);
    expect(find.text('Product 0'), findsOneWidget);
    expect(find.text('Product 2'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Product 11')).dx,
      lessThan(tester.getTopLeft(find.text('Product 0')).dx));
    await advance(tester);
    expect(find.text('Product 11'), findsNothing);
    expect(find.text('Product 0'), findsOneWidget);
    expect(find.text('Product 3'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('hover pauses autoplay and leaving resumes it', (tester) async {
    await mount(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getCenter(find.text('Product 1')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 8));
    expect(find.text('Product 0'), findsOneWidget);
    await mouse.moveTo(const Offset(10, 700));
    await tester.pump();
    await advance(tester, first: true);
    expect(find.text('Product 0'), findsNothing);
    expect(find.text('Product 4'), findsOneWidget);
    await mouse.removePointer();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('reduced motion keeps the recent products stationary', (tester) async {
    await mount(tester, reduced: true);
    await tester.pump(const Duration(seconds: 12));
    expect(find.text('Product 0'), findsOneWidget);
    expect(find.text('Product 4'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a short row does not duplicate products or start a loop', (tester) async {
    await mount(tester, count: 3);
    await tester.pump(const Duration(seconds: 12));
    expect(find.text('Product 0'), findsOneWidget);
    expect(find.text('Product 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('manual carousel controls work with reduced motion', (tester) async {
    await mount(tester, reduced: true, controls: true);
    await tester.tap(find.byTooltip('Next product'));
    await tester.pumpAndSettle();
    expect(find.text('Product 4'), findsOneWidget);
    expect(find.text('Product 0'), findsNothing);
    await tester.tap(find.byTooltip('Previous product'));
    await tester.pumpAndSettle();
    expect(find.text('Product 0'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('pause control prevents automatic movement', (tester) async {
    await mount(tester, controls: true);
    await tester.tap(find.byTooltip('Pause automatic browsing'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 8));
    expect(find.text('Product 0'), findsOneWidget);
    expect(find.byTooltip('Resume automatic browsing'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Home can start paused while keeping manual navigation', (tester) async {
    await mount(tester, controls: true, autoplayInitially: false);
    await tester.pump(const Duration(seconds: 12));
    expect(find.text('Product 0'), findsOneWidget);
    expect(find.byTooltip('Resume automatic browsing'), findsOneWidget);
    await tester.tap(find.byTooltip('Next product'));
    await tester.pumpAndSettle();
    expect(find.text('Product 4'), findsOneWidget);
    expect(find.text('Product 0'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('arrow-free carousel supports swipe in both directions', (tester) async {
    await mount(tester, controls: true, arrows: false, autoplayInitially: false);
    expect(find.byTooltip('Next product'), findsNothing);
    expect(find.byTooltip('Previous product'), findsNothing);
    expect(find.byTooltip('Resume automatic browsing'), findsOneWidget);
    await tester.drag(find.text('Product 2'), const Offset(-160, 0));
    await tester.pumpAndSettle();
    expect(find.text('Product 4'), findsOneWidget);
    expect(find.text('Product 0'), findsNothing);
    await tester.drag(find.text('Product 2'), const Offset(160, 0));
    await tester.pumpAndSettle();
    expect(find.text('Product 0'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Home product carousel rotates automatically with no buttons', (tester) async {
    await mount(tester, controls: false, arrows: false, autoplayInitially: true);
    expect(find.byType(IconButton), findsNothing);
    expect(find.text('Product 0'), findsOneWidget);
    await advance(tester, first: true);
    expect(find.text('Product 0'), findsNothing);
    expect(find.text('Product 4'), findsOneWidget);
    expect(find.byType(IconButton), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

}
