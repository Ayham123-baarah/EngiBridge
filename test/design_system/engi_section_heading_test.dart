import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/widgets/engi_section_heading.dart';

void main() {
  testWidgets('section actions reflow at narrow widths and remain usable', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    var opened = false;
    for (final width in [320.0, 900.0]) {
      tester.view.physicalSize = Size(width, 700);
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: Padding(
        padding: const EdgeInsets.all(16),
        child: EngiSectionHeading(
          title: 'Recently added',
          subtitle: 'Discover the latest components and student listings.',
          actions: [
            IconButton(onPressed: () {}, tooltip: 'Refresh', icon: const Icon(Icons.refresh)),
            TextButton(onPressed: () => opened = true, child: const Text('View marketplace')),
          ],
        ),
      ))));
      await tester.pumpAndSettle();
      expect(find.text('Recently added'), findsOneWidget);
      expect(tester.takeException(), isNull);
      opened = false;
      await tester.tap(find.text('View marketplace'));
      expect(opened, isTrue);
    }
  });
}
