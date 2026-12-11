import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/widgets/engi_carousel_clock.dart';
import 'package:engibridge/design_system/widgets/engi_hero_slider.dart';
import 'package:engibridge/design_system/widgets/engi_recent_products_slider.dart';

void main() {
  testWidgets('Home hero and products share a start, progress and end frame', (tester) async {
    tester.view.physicalSize = const Size(1180, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final clock = EngiCarouselClock();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: Column(children: [
        EngiHeroSlider(onNavigate: (_) {}, clock: clock),
        EngiRecentProductsSlider(clock: clock, showControls: false,
          showNavigationArrows: false, header: const Text('Recently added'),
          cards: List.generate(12, (i) => Center(child: Text('Product $i')))),
      ]),
    ))));
    await tester.pumpAndSettle();
    final first = find.text('Product 0');
    final initialX = tester.getCenter(first).dx;
    final step = tester.getCenter(find.text('Product 1')).dx - initialX;
    await tester.pump(const Duration(seconds: 6));
    final incoming = find.byKey(const ValueKey('hero-incoming'));
    expect(incoming, findsOneWidget);
    expect(find.text('Product 4'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 260));
    final heroProgress = 1 - tester.widget<FractionalTranslation>(incoming).translation.dx;
    final productProgress = (initialX - tester.getCenter(first).dx) / step;
    expect(heroProgress, inInclusiveRange(.1, .9));
    expect(productProgress, closeTo(heroProgress, .01));
    await tester.pumpAndSettle();
    expect(incoming, findsNothing);
    expect(first, findsNothing);
    expect(find.text('Great ideas start here.'), findsOneWidget);
    expect(find.text('Product 4'), findsOneWidget);
    expect(find.byType(IconButton), findsNothing);
    clock.active = false;
    await tester.pump(const Duration(seconds: 12));
    expect(find.text('Great ideas start here.'), findsOneWidget);
    expect(find.text('Product 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    clock.dispose();
  });

  testWidgets('shared clock defers both participants while either is busy', (tester) async {
    final clock = EngiCarouselClock();
    var first = 0;
    var second = 0;
    var busy = true;
    void hero() => first++;
    void products() => second++;
    clock.attach(hero, isBusy: () => false);
    clock.attach(products, isBusy: () => busy);
    await tester.pump(EngiCarouselClock.interval);
    expect([first, second], [0, 0]);
    busy = false;
    await tester.pump(EngiCarouselClock.interval);
    expect([first, second], [1, 1]);
    clock.detach(products);
    await tester.pump(EngiCarouselClock.interval);
    expect([first, second], [2, 1]);
    clock.dispose();
  });
}
