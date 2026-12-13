import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/widgets/engi_workspace_modal.dart';
import 'package:engibridge/design_system/widgets/engi_floating_messenger.dart';

void main() {
  testWidgets('workspace modal leaves the underlying page and its scroll position intact', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = ScrollController();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (context) =>
      Column(children: [
        TextButton(onPressed: () => showEngiWorkspaceModal<void>(context, title: 'Editor', maxWidth: 820,
          builder: (context) => Scaffold(appBar: AppBar(title: const Text('Editor'),
            actions: [IconButton(tooltip: 'Close editor', onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close))]))), child: const Text('Open editor')),
        Expanded(child: ListView.builder(controller: controller, itemCount: 100, itemExtent: 48,
          itemBuilder: (_, index) => Text('Component $index'))),
      ])))));
    controller.jumpTo(650);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open editor'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    expect(controller.offset, 650);
    expect(tester.getSize(find.byType(AppBar)).width, lessThan(1280));
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    await tester.tap(find.byTooltip('Close editor'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(controller.offset, 650);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('floating messenger allows background navigation and keeps its draft when minimized', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var minimized = false, expanded = false, opened = true, page = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: StatefulBuilder(builder: (context, update) =>
      Stack(fit: StackFit.expand, children: [
        Align(alignment: Alignment.topLeft, child: TextButton(
          onPressed: () => update(() => page++), child: Text('Page $page'))),
        if (opened) EngiFloatingMessenger(minimized: minimized, expanded: expanded,
          onMinimize: () => update(() => minimized = !minimized),
          onExpand: () => update(() => expanded = !expanded),
          onClose: () => update(() => opened = false),
          child: const Center(child: SizedBox(width: 240, child: TextField(
            key: ValueKey('chat-draft'), decoration: InputDecoration(hintText: 'Draft'))))),
      ])))));
    await tester.pumpAndSettle();
    final titlebar = find.byKey(const ValueKey('messenger-titlebar'));
    expect(tester.getSize(titlebar).width, 680);
    final field = find.byKey(const ValueKey('chat-draft'));
    await tester.enterText(field, 'Is this available?');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Minimize messenger'));
    await tester.pumpAndSettle();
    expect(field, findsNothing);
    expect(tester.getSize(titlebar).width, 310);
    await tester.tap(find.text('Page 0'));
    await tester.pumpAndSettle();
    expect(find.text('Page 1'), findsOneWidget);
    await tester.tap(find.byTooltip('Restore messenger'));
    await tester.pumpAndSettle();
    expect(find.text('Is this available?'), findsOneWidget);
    await tester.tap(find.byTooltip('Expand messenger'));
    await tester.pumpAndSettle();
    expect(tester.getSize(titlebar).width, 1240);
    expect(find.text('Is this available?'), findsOneWidget);
    await tester.tap(find.byTooltip('Close messenger'));
    await tester.pumpAndSettle();
    expect(find.text('Messenger'), findsNothing);
    expect(find.text('Page 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
