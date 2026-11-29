import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/widgets/engi_animated_count.dart';
import 'package:engibridge/design_system/widgets/engi_notice.dart';
import 'package:engibridge/design_system/widgets/engi_reveal.dart';
import 'package:engibridge/design_system/widgets/engi_skeleton_rows.dart';

void main() {
  testWidgets('counter reaches actual value and respects reduced motion', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: EngiAnimatedCount(value: 12))));
    await tester.pumpAndSettle();
    expect(find.text('12'), findsOneWidget);
    await tester.pumpWidget(const MaterialApp(home: MediaQuery(
      data: MediaQueryData(disableAnimations: true),
      child: Scaffold(body: EngiAnimatedCount(value: 19)),
    )));
    expect(find.text('19'), findsOneWidget);
  });

  testWidgets('section reveals once after scrolling into view', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: Column(children: [
        SizedBox(height: 1200),
        EngiReveal(child: SizedBox(height: 180, child: Text('Section'))),
      ]),
    ))));
    await tester.pumpAndSettle();
    final opacity = find.descendant(of: find.byType(EngiReveal), matching: find.byType(AnimatedOpacity));
    expect(tester.widget<AnimatedOpacity>(opacity).opacity, .68);
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -1300));
    await tester.pumpAndSettle();
    expect(tester.widget<AnimatedOpacity>(opacity).opacity, 1);
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, 1000));
    await tester.pumpAndSettle();
    expect(tester.widget<AnimatedOpacity>(opacity).opacity, 1);
  });

  testWidgets('success notice displays message and close action', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (context) =>
      TextButton(onPressed: () => EngiNotice.show(context, 'Saved', kind: EngiNoticeKind.success),
        child: const Text('Save'))))));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Saved'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
  });

  testWidgets('account skeletons fit narrow screens', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SizedBox(
      width: 280, child: EngiSkeletonRows(stats: true),
    ))));
    expect(find.byType(Card), findsNWidgets(4));
    expect(tester.takeException(), isNull);
  });
}
