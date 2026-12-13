import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:engibridge/design_system/widgets/engi_home_ai_tools.dart';
import 'package:engibridge/screens/ai_tools_screen.dart';

void main() {
  testWidgets('home AI cards switch between Arabic and English', (tester) async {
    tester.view.physicalSize = const Size(1100, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    AiToolsView? selected;
    Widget app(String language) => MaterialApp(
      locale: Locale(language),
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(body: SingleChildScrollView(
        child: EngiHomeAiTools(onOpen: (view) => selected = view),
      )),
    );
    await tester.pumpWidget(app('ar'));
    await tester.pumpAndSettle();
    expect(find.text('الأدوات الهندسية الذكية'), findsOneWidget);
    expect(find.text('مستشار المشاريع الذكي'), findsOneWidget);
    expect(find.text('AI Project Advisor'), findsNothing);
    expect(Directionality.of(tester.element(find.text('مستشار المشاريع الذكي'))), TextDirection.rtl);
    await tester.tap(find.text('اكتشف الأفكار'));
    await tester.pumpAndSettle();
    expect(selected, AiToolsView.advisor);
    await tester.pumpWidget(app('en'));
    await tester.pumpAndSettle();
    expect(find.text('AI Project Advisor'), findsOneWidget);
    expect(find.text('مستشار المشاريع الذكي'), findsNothing);
    expect(tester.takeException(), isNull);
  });


  for (final width in [320.0, 1100.0]) {
    testWidgets('AI preview links at width $width', (tester) async {
      tester.view.physicalSize = Size(width, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      AiToolsView? selected;
      await tester.pumpWidget(MaterialApp(home: Scaffold(
        body: SingleChildScrollView(child: EngiHomeAiTools(
          onOpen: (view) => selected = view,
        )),
      )));
      expect(find.textContaining('Under development'), findsNothing);
      expect(find.text('Explore preview'), findsNothing);
      expect(find.text('Intelligent tools for every stage of your engineering journey.'), findsOneWidget);
      await tester.pumpAndSettle();
      final first = tester.getTopLeft(find.text('AI Project Advisor'));
      final second = tester.getTopLeft(find.text('Project Planner'));
      if (width < 620) {
        expect(second.dy, greaterThan(first.dy));
      } else {
        expect(second.dx, greaterThan(first.dx));
        expect(second.dy, closeTo(first.dy, 1));
      }
      final links = {
        'AI Project Advisor': AiToolsView.advisor,
        'Project Planner': AiToolsView.planner,
        'Compatibility Checker': AiToolsView.compatibility,
        'Component Identifier': AiToolsView.identifier,
        'Explore tools': AiToolsView.list,
        'Discover ideas': AiToolsView.advisor,
        'Plan your project': AiToolsView.planner,
        'Check compatibility': AiToolsView.compatibility,
        'Identify a component': AiToolsView.identifier,
      };
      for (final entry in links.entries) {
        final target = find.text(entry.key);
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
        expect(selected, entry.value);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('AI cards respect reduced motion', (tester) async {
    await tester.pumpWidget(MaterialApp(home: MediaQuery(
      data: const MediaQueryData(disableAnimations: true),
      child: Scaffold(body: SingleChildScrollView(child: EngiHomeAiTools(onOpen: (_) {}))),
    )));
    await tester.pumpAndSettle();
    final scales = tester.widgetList<AnimatedScale>(find.byType(AnimatedScale));
    expect(scales, isNotEmpty);
    expect(scales.every((widget) => widget.scale == 1 && widget.duration == Duration.zero), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AI screen opens requested preview and can return to list',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: AiToolsScreen(initialView: AiToolsView.identifier),
    ));
    expect(find.text('AI Component Identifier'), findsOneWidget);
    await tester.tap(find.text('Back to AI Tools'));
    await tester.pumpAndSettle();
    expect(find.text('EngiBridge AI Tools'), findsOneWidget);
  });
}
