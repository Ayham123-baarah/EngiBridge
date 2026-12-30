import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/widgets/engi_hero_slider.dart';

Future<void> swipe(WidgetTester tester, {required bool forward}) async {
  final banner = tester.getRect(find.byType(EngiHeroSlider));
  // Start inside the picture, clear of interactive text and CTA buttons.
  final start = Offset(banner.left + banner.width * (forward ? .84 : .55),
    banner.bottom - 28);
  await tester.timedDragFrom(start, Offset(forward ? -banner.width * .42 : banner.width * .35, 0),
    const Duration(milliseconds: 450));
}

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
      final initialFrame = tester.getRect(find.byType(Card));
      final initialLabel = tester.getTopLeft(find.text('MARKETPLACE'));
      final initialTitle = tester.getTopLeft(find.text('Build something extraordinary.'));
      final initialAction = tester.getTopLeft(find.byType(FilledButton));
      void checkLayout(String label, String title) {
        expect(tester.getRect(find.byType(Card)), initialFrame);
        expect(tester.getTopLeft(find.text(label)), initialLabel);
        expect(tester.getTopLeft(find.text(title)), initialTitle);
        expect(tester.getTopLeft(find.byType(FilledButton)), initialAction);
      }
      await tester.tap(find.text('Explore marketplace'));
      expect(selected, 2);
      expect(find.descendant(of: find.byType(EngiHeroSlider),
        matching: find.byType(ShaderMask)), width >= 720 ? findsOneWidget : findsNothing);
      await swipe(tester, forward: true);
      await tester.pumpAndSettle();
      expect(find.text('Browse projects'), findsOneWidget);
      checkLayout('PROJECTS', 'Great ideas start here.');
      expect(find.descendant(of: find.byType(EngiHeroSlider),
        matching: find.byType(ShaderMask)), width >= 720 ? findsOneWidget : findsNothing);
      await swipe(tester, forward: true);
      await tester.pumpAndSettle();
      expect(find.text('Explore AI tools'), findsNothing);
      expect(find.text('Explore community'), findsOneWidget);
      checkLayout('COMMUNITY', 'Connect. Create. Collaborate.');
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);
      await tester.tap(find.text('Explore community'));
      expect(selected, 7);
      expect(find.descendant(of: find.byType(EngiHeroSlider),
        matching: find.byType(ShaderMask)), width >= 720 ? findsOneWidget : findsNothing);
      await swipe(tester, forward: false);
      await tester.pumpAndSettle();
      expect(find.text('Browse projects'), findsOneWidget);
      await swipe(tester, forward: true);
      await tester.pumpAndSettle();
      await swipe(tester, forward: true);
      await tester.pumpAndSettle();
      expect(find.text('Explore marketplace'), findsOneWidget);
      expect(find.text('Explore AI tools'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('autoplay advances without visible navigation controls', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: EngiHeroSlider(onNavigate: (_) {}),
    ))));
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('Browse projects'), findsOneWidget);
    expect(find.byType(IconButton), findsNothing);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('Explore community'), findsOneWidget);
    expect(find.text('Explore AI tools'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('desktop image fills the full banner height', (tester) async {
    tester.view.physicalSize = const Size(1180, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: EngiHeroSlider(onNavigate: (_) {}),
    ))));
    final banner = tester.getRect(find.byType(Card));
    final photo = tester.getRect(find.byType(Image));
    expect(banner.height, greaterThanOrEqualTo(290));
    expect(banner.height, lessThanOrEqualTo(320));
    expect(photo.top, closeTo(banner.top, 1));
    expect(photo.bottom, closeTo(banner.bottom, 1));
    expect(photo.left, closeTo(banner.left + banner.width * .45, 1));
    expect(photo.right, closeTo(banner.right, 1));
    expect(find.byType(IconButton), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('hero slides horizontally with continuous viewport coverage', (tester) async {
    tester.view.physicalSize = const Size(1180, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: EngiHeroSlider(onNavigate: (_) {}),
    ))));
    await tester.pumpAndSettle();
    final banner = tester.getRect(find.byType(Card));
    await tester.pump(const Duration(seconds: 6));
    final incoming = find.byKey(const ValueKey('hero-incoming'));
    final outgoing = find.byKey(const ValueKey('hero-outgoing'));
    for (final ms in [0, 130, 130, 130]) {
      await tester.pump(Duration(milliseconds: ms));
      expect(find.text('Great ideas start here.'), findsOneWidget);
      expect(find.text('Build something extraordinary.'), findsOneWidget);
      final enter = tester.widget<FractionalTranslation>(incoming).translation.dx;
      final leave = tester.widget<FractionalTranslation>(outgoing).translation.dx;
      expect(enter, inInclusiveRange(0, 1));
      expect(leave, inInclusiveRange(-1, 0));
      expect(enter - leave, closeTo(1, .0001));
      expect(tester.getRect(find.byType(Card)), banner);
      expect(tester.takeException(), isNull);
    }
    await tester.pumpAndSettle();
    expect(outgoing, findsNothing);
    expect(incoming, findsNothing);
    expect(find.text('Build something extraordinary.'), findsNothing);
    expect(find.text('Great ideas start here.'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(tester.getRect(find.byType(Card)), banner);
    await tester.pumpWidget(const SizedBox());
  });

}
