import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/widgets/engi_loading_cards.dart';

void main() {
  for (final width in [320.0, 1180.0]) {
    testWidgets('loading cards fit $width', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const MaterialApp(home: Scaffold(
        body: SingleChildScrollView(child: EngiLoadingCards()))));
      expect(find.byType(Card), findsNWidgets(width < 620 ? 2 : 4));
      expect(tester.takeException(), isNull);
    });
  }
}
