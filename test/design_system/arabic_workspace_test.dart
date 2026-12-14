import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/screens/ai_tools_screen.dart';
import 'package:engibridge/screens/community_screen.dart';
import 'package:engibridge/screens/messaging_activity_screen.dart';

Widget _app(Widget screen, String language) => MaterialApp(
  locale: Locale(language),
  supportedLocales: const [Locale('en'), Locale('ar')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: Scaffold(body: screen),
);

void main() {
  testWidgets('community displays Arabic labels and RTL layout', (tester) async {
    final screen = CommunityScreen(onFindPeople: () {}, onProjects: () {});
    await tester.pumpWidget(_app(screen, 'ar'));
    await tester.pumpAndSettle();
    expect(find.text('المجتمع'), findsOneWidget);
    expect(find.text('استكشف المجتمع'), findsNothing);
    expect(find.text('Explore the network'), findsNothing);
    expect(Directionality.of(tester.element(find.text('المجتمع'))), TextDirection.rtl);
    await tester.pumpWidget(_app(screen, 'en'));
    await tester.pumpAndSettle();
    expect(find.text('Explore the network'), findsNothing);
    expect(Directionality.of(tester.element(find.text('Community'))), TextDirection.ltr);
    expect(tester.takeException(), isNull);
  });

  for (final width in [800.0,1280.0]) {
    testWidgets('community uses one feed and no duplicate search at $width', (tester) async {
      await tester.binding.setSurfaceSize(Size(width,900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(_app(CommunityScreen(onFindPeople: () {},onProjects: () {}),'en'));
      await tester.pumpAndSettle();
      expect(find.text('Community'),findsOneWidget);
      expect(find.text('Explore the network'),findsNothing);
      expect(find.text('Search posts'),findsNothing);
      expect(find.byType(TextField),findsNothing);
      final scrollbar = find.byType(Scrollbar);
      final feed = find.byType(ListView);
      expect(scrollbar,findsOneWidget);
      expect(feed,findsOneWidget);
      expect(tester.getRect(scrollbar).right,width);
      expect(tester.getSize(feed).width,width);
      expect(tester.widget<Scrollbar>(scrollbar).scrollbarOrientation,ScrollbarOrientation.right);
      expect(tester.widget<Scrollbar>(scrollbar).controller,
        same(tester.widget<ListView>(feed).controller));
      if (width == 1280) {
        final padding = tester.widget<ListView>(feed).padding! as EdgeInsets;
        expect(width-padding.horizontal,820);
      }
      expect(tester.takeException(),isNull);
    });
  }

  testWidgets('AI tools support Arabic and English search terms', (tester) async {
    await tester.pumpWidget(_app(const AiToolsScreen(searchQuery: 'مخطط'), 'ar'));
    await tester.pumpAndSettle();
    expect(find.text('مخطط المشاريع'), findsOneWidget);
    expect(find.text('فاحص التوافق'), findsNothing);
    await tester.pumpWidget(_app(const AiToolsScreen(searchQuery: 'Compatibility'), 'en'));
    await tester.pumpAndSettle();
    expect(find.text('Compatibility Checker'), findsOneWidget);
    expect(find.text('Project Planner'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('notification age preserves the English contract and supports Arabic', () {
    final now = DateTime(2026, 12, 13, 12);
    final date = now.subtract(const Duration(days: 10));
    expect(notificationAge(date, now), '10 days ago');
    expect(notificationAge(date, now, arabic: true), 'قبل 10 يوم');
  });
}
