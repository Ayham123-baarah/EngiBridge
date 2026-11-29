import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/widgets/engi_latest_project.dart';

EngiPublishedProjectPreview project(int i, {int? views}) => EngiPublishedProjectPreview(
  id: '$i', title: 'Project $i', category: 'Robotics',
  summary: 'Engineering project summary', authorName: 'Author $i',
  publishedAt: DateTime(2026, 11, i), tags: const ['Arduino'], views: views,
);

Future<void> mount(WidgetTester tester, double width, EngiLatestProject widget) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(home: Scaffold(
    body: SingleChildScrollView(child: widget),
  )));
  await tester.pumpAndSettle();
}

void main() {
  for (final width in [320.0, 800.0]) {
    testWidgets('latest projects empty state fits width $width', (tester) async {
      var browsed = false;
      await mount(tester, width, EngiLatestProject(onBrowse: () => browsed = true));
      expect(find.text('Latest projects'), findsOneWidget);
      expect(find.textContaining('No published projects yet'), findsOneWidget);
      expect(find.textContaining('under development'), findsNothing);
      expect(find.text('Publish a project'), findsNothing);
      await tester.tap(find.text('Explore all projects'));
      expect(browsed, isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('shows only three newest projects with genuine optional metrics and actions', (tester) async {
    String? opened;
    String? author;
    var publish = false;
    await mount(tester, 1180, EngiLatestProject(
      onBrowse: () {},
      projects: [project(1), project(3), project(2), project(4, views: 17)],
      onOpenProject: (p) => opened = p.id,
      onOpenAuthor: (p) => author = p.id,
      onPublish: () => publish = true,
    ));
    expect(find.text('Project 1'), findsNothing);
    expect(find.text('Project 2'), findsOneWidget);
    expect(find.text('Project 3'), findsOneWidget);
    expect(find.text('Project 4'), findsOneWidget);
    expect(find.text('17'), findsOneWidget);
    expect(find.text('0'), findsNothing);
    final first = tester.getTopLeft(find.text('Project 4'));
    final second = tester.getTopLeft(find.text('Project 3'));
    final third = tester.getTopLeft(find.text('Project 2'));
    expect(first.dx, lessThan(second.dx));
    expect(second.dx, lessThan(third.dx));
    expect(first.dy, second.dy);
    expect(second.dy, third.dy);
    await tester.tap(find.text('Author 3'));
    expect(author, '3');
    expect(opened, isNull);
    await tester.tap(find.text('Project 4'));
    expect(opened, '4');
    await tester.ensureVisible(find.text('Publish a project'));
    await tester.tap(find.text('Publish a project'));
    expect(publish, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('published cards stack on narrow screens', (tester) async {
    await mount(tester, 320, EngiLatestProject(
      onBrowse: () {}, projects: [project(1), project(2)],
      onOpenProject: (_) {},
    ));
    expect(tester.getTopLeft(find.text('Project 2')).dy,
      lessThan(tester.getTopLeft(find.text('Project 1')).dy));
    expect(tester.takeException(), isNull);
  });
}
