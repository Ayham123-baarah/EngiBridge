import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/widgets/engi_workspace_header.dart';

void main() {
  for (final width in [320.0, 1320.0]) {
    testWidgets('shared workspace header fits $width and dispatches search', (tester) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      String? submitted;
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: Column(children: [
        EngiWorkspaceHeader(controller: controller, displayName: 'Test member',
          onSubmitted: (value) => submitted = value),
      ]))));
      expect(find.text('Welcome, Test'), width >= 660 ? findsOneWidget : findsNothing);
      await tester.enterText(find.byType(TextField), 'Arduino');
      await tester.tap(find.byTooltip('Search marketplace'));
      expect(submitted, 'Arduino');
      expect(tester.takeException(), isNull);
    });
  }
}
