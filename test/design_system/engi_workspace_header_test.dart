import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/widgets/engi_workspace_header.dart';

void main() {
  testWidgets('suggestion click opens exact option; enter submits raw query; outside closes',
      (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    String? submitted;
    String? opened;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Column(children: [
      EngiWorkspaceHeader(controller: controller,
        suggestions: (query) => query.isEmpty ? [] : const [
          EngiSearchSuggestion(id: 'a', name: 'Arduino Uno', price: '₪20', supplier: 'Store A'),
          EngiSearchSuggestion(id: 'b', name: 'Arduino Uno', price: '₪30', supplier: 'Store B'),
        ],
        onSubmitted: (value) => submitted = value,
        onSuggestionSelected: (option) => opened = option.id),
      const Expanded(child: Center(child: Text('Outside search'))),
    ]))));
    await tester.enterText(find.byType(TextField), 'ard');
    await tester.pumpAndSettle();
    expect(find.text('₪30'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('search-suggestion-b')));
    await tester.pumpAndSettle();
    expect(opened, 'b');
    expect(submitted, isNull);
    await tester.enterText(find.byType(TextField), 'ard');
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(submitted, 'ard');
    expect(opened, 'b');
    expect(find.byKey(const ValueKey('search-suggestion-a')), findsNothing);
    await tester.enterText(find.byType(TextField), 'ardu');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Outside search'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('search-suggestion-a')), findsNothing);
    expect(tester.takeException(), isNull);
  });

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
