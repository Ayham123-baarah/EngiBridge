import 'dart:ui' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:engibridge/screens/admin_dashboard_overview.dart';
void main(){
  testWidgets('dashboard keeps all six actions accessible and chart cards aligned', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var clicked = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: AdminDashboardOverview(
        metrics: [AdminMetric('Published projects', null, Icons.folder, () {})],
        tasks: const [],
        actions: List.generate(6, (i) => AdminAction('Action $i', 'Description', Icons.add, () => clicked++)),
        activity: List.generate(4, (i) => AdminActivity('Event $i', 'Detail', DateTime(2026, 12, 15), Icons.history)),
        history: List.generate(7, (i) => {'day':'2026-12-0${i+1}','users':i,'components':i}),
        days: 7, onDaysChanged: (_) {}, onAudit: () {}, extraMetrics: const {},
      ),
    ))));
    await tester.pumpAndSettle();
    expect(find.text('—'), findsOneWidget);
    final chart = find.ancestor(of:find.text('User growth trend'),matching:find.byType(Card)).first;
    final recent = find.ancestor(of:find.text('Recent activity'),matching:find.byType(Card)).first;
    expect(tester.getSize(chart).height, closeTo(tester.getSize(recent).height, 1));
    final trend = find.byKey(const ValueKey('admin-trend-users'));
    final plot = tester.getRect(trend);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: plot.center);
    await mouse.moveTo(Offset(plot.right - 4, plot.center.dy));
    await tester.pump();
    final valueTooltip = find.byKey(const ValueKey('admin-chart-value-tooltip'));
    expect(valueTooltip, findsOneWidget);
    expect(find.descendant(of:valueTooltip,matching:find.text('Dec 7 · 6')),findsOneWidget);
    await mouse.moveTo(const Offset(1,1));
    await tester.pump();
    expect(valueTooltip, findsNothing);
    await mouse.removePointer();
    for (var i=0;i<4;i++) { expect(find.text('Action $i'), findsOneWidget); }
    final more = find.byTooltip('More actions');
    await tester.ensureVisible(more);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(find.text('Action 4'), findsOneWidget);
    expect(find.text('Action 5'), findsOneWidget);
    await tester.tap(find.text('Action 5'));
    expect(clicked, 1);
    expect(tester.takeException(), isNull);
  });

  test('dashboard series selects requested window without fabricating points',(){
    final rows=List.generate(90,(i)=>{'users':i,'components':i*2});
    expect(adminSeries(rows,'users',7),[83,84,85,86,87,88,89]);
    expect(adminSeries(rows,'components',30).first,120);
    expect(adminSeries(rows,'users',90).length,90);
    expect(adminSeries([],'users',30),isEmpty);
  });
}
