import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/widgets/engi_hero_slider.dart';

void main() {
  for (final width in [320.0, 800.0, 1180.0]) {
    testWidgets('hero slides navigate and fit $width', (tester) async {
      tester.view.physicalSize = Size(width, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      int? selected;
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
        child: EngiHeroSlider(onNavigate: (i) => selected = i),
      ))));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Explore marketplace'));
      expect(selected, 2);
      await tester.tap(find.byTooltip('Next slide'));
      await tester.pumpAndSettle();
      expect(find.text('Browse projects'), findsOneWidget);
      await tester.tap(find.byTooltip('Next slide'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Explore AI tools'));
      expect(selected, 3);
      await tester.tap(find.byTooltip('Next slide'));
      await tester.pumpAndSettle();
      expect(find.text('Coming soon'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('autoplay can pause and resume', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: EngiHeroSlider(onNavigate: (_) {}),
    ))));
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('Browse projects'), findsOneWidget);
    await tester.tap(find.byTooltip('Pause autoplay'));
    await tester.pump(const Duration(seconds: 12));
    expect(find.text('Browse projects'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
