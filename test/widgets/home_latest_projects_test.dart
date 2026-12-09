import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/models/hardware_project.dart';
import 'package:engibridge/screens/home_latest_projects.dart';
import 'package:engibridge/services/hardware_projects_repository.dart';
import 'package:engibridge/services/project_favorites_store.dart';

const _project = HardwareProject(id: 'project-1', title: 'Dual Head CNC',
  type: 'GRADUATION', ownerName: 'Engineer',
  category: HardwareProjectCategory(id: 1, name: 'Robotics'),
  shortDescription: 'A real CNC prototype');

class _Repository extends HardwareProjectsRepository {
  int requests = 0;
  final saved = <String>{};
  Completer<HardwareProjectPage> pending = Completer<HardwareProjectPage>();

  @override
  Future<HardwareProjectPage> page({bool mine = false, int page = 1,
      String query = '', int? categoryId, String? type}) {
    expect(mine, isFalse);
    expect(page, 1);
    requests++;
    return pending.future;
  }

  @override
  Future<Set<String>> savedIds() async => Set.of(saved);

  @override
  Future<void> setSaved(String id, bool value) async {
    if (value) {
      saved.add(id);
    } else {
      saved.remove(id);
    }
  }
}

void main() {
  testWidgets('Home shows approved cards, saves them and keeps them during refresh', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = _Repository();
    final store = ProjectFavoritesStore(repository);
    await store.load();
    addTearDown(store.dispose);
    var browsed = false;
    var changes = 0;
    Widget app(bool active, {int version = 0}) => MaterialApp(home: Scaffold(
      body: SingleChildScrollView(child: HomeLatestProjects(
        repository: repository, projectFavorites: store, active: active,
        refreshVersion: version, onSavedChanged: () => changes++,
        onBrowse: () => browsed = true)),
    ));
    await tester.pumpWidget(app(true));
    expect(find.text('Latest projects'), findsOneWidget);
    expect(find.textContaining('No published projects yet'), findsNothing);
    repository.pending.complete(const HardwareProjectPage(items: [_project], hasMore: false));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-project-project-1')), findsOneWidget);
    expect(find.text('Dual Head CNC'), findsOneWidget);
    expect(find.byTooltip('Next project'), findsNothing);
    // A single project still has visual hover motion even without autoplay.
    final showcase = find.byKey(const ValueKey('home-project-showcase-hover'));
    final lift = find.descendant(of: showcase, matching: find.byWidgetPredicate(
      (widget) => widget is Transform && !widget.transformHitTests,
    ));
    expect(tester.widget<Transform>(lift).transform.storage[13], 0);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(10, 850));
    await mouse.moveTo(tester.getCenter(find.text('Dual Head CNC')));
    await tester.pumpAndSettle();
    expect(tester.widget<Transform>(lift).transform.storage[13], closeTo(-4, .01));
    await mouse.moveTo(const Offset(10, 850));
    await tester.pumpAndSettle();
    expect(tester.widget<Transform>(lift).transform.storage[13], closeTo(0, .01));
    await mouse.removePointer();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save project'));
    await tester.pumpAndSettle();
    expect(store.contains(_project.id), isTrue);
    expect(changes, 1);
    expect(find.byTooltip('Remove saved project'), findsOneWidget);
    await tester.tap(find.text('View all projects'));
    expect(browsed, isTrue);

    await tester.pumpWidget(app(false));
    await tester.pumpWidget(app(true));
    await tester.pumpAndSettle();
    expect(repository.requests, 1);

    repository.pending = Completer<HardwareProjectPage>();
    await tester.tap(find.byTooltip('Refresh latest projects'));
    await tester.pump();
    expect(find.text('Dual Head CNC'), findsOneWidget);
    expect(repository.requests, 2);
    repository.pending.complete(const HardwareProjectPage(items: [], hasMore: false));
    await tester.pumpAndSettle();
    expect(find.textContaining('No published projects yet'), findsOneWidget);

    repository.pending = Completer<HardwareProjectPage>();
    await tester.pumpWidget(app(false, version: 1));
    expect(repository.requests, 2);
    await tester.pumpWidget(app(true, version: 1));
    expect(repository.requests, 3);
    repository.pending.complete(const HardwareProjectPage(items: [_project], hasMore: false));
    await tester.pumpAndSettle();
    expect(find.text('Dual Head CNC'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('showcase rotates only five projects and pauses when Home is inactive', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = _Repository();
    Widget app(bool active) => MaterialApp(home: Scaffold(
      body: SingleChildScrollView(child: HomeLatestProjects(
        repository: repository, active: active, onBrowse: () {},
      )),
    ));
    await tester.pumpWidget(app(true));
    repository.pending.complete(HardwareProjectPage(
      items: List.generate(6, (i) => HardwareProject(
        id: 'slide-$i', title: 'Prototype $i', type: 'GRADUATION',
        ownerName: 'Engineer', category: const HardwareProjectCategory(id: 1, name: 'Robotics'),
        shortDescription: 'Project summary',
      )), hasMore: false,
    ));
    await tester.pumpAndSettle();
    expect(find.text('Prototype 0'), findsOneWidget);
    expect(find.byTooltip('Show project 1'), findsNothing);
    expect(find.byTooltip('Next project'), findsNothing);
    expect(find.byTooltip('Previous project'), findsNothing);
    expect(find.byTooltip('Pause project autoplay'), findsNothing);
    expect(find.byKey(const ValueKey('home-project-overlay-controls')), findsNothing);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('Prototype 1'), findsOneWidget);
    await tester.pumpWidget(app(false));
    await tester.pump(const Duration(seconds: 12));
    await tester.pumpAndSettle();
    expect(find.text('Prototype 1'), findsOneWidget);
    await tester.pumpWidget(app(true));
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('Prototype 2'), findsOneWidget);
    for (final i in [3, 4, 0]) {
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(find.text('Prototype $i'), findsOneWidget);
      expect(find.text('Prototype 5'), findsNothing);
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('carousel keeps the next section and actions fixed with longer projects',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repository = _Repository();
      final store = ProjectFavoritesStore(repository);
      await store.load();
      addTearDown(store.dispose);
      const longProject = HardwareProject(id: 'long-project',
        title: 'Echo Vision - AI-Powered Automated Recycling Sorting System',
        type: 'GRADUATION', ownerName: 'Another engineer',
        university: 'An-Najah National University',
        category: HardwareProjectCategory(id: 2, name: 'AI with Hardware'),
        shortDescription: 'An automated recycling system that uses a custom-trained '
          'AI model, camera, conveyor belt and robotic arm to recognize and sort '
          'plastic, metal and cardboard containers without human intervention.');
      await tester.pumpWidget(MaterialApp(home: Scaffold(
        body: SingleChildScrollView(child: Column(children: [
          HomeLatestProjects(repository: repository, projectFavorites: store, onBrowse: () {}),
          const Text('Following section'),
        ])),
      )));
      repository.pending.complete(const HardwareProjectPage(
        items: [_project, longProject], hasMore: false));
      await tester.pumpAndSettle();
      final section = find.text('Following section');
      final action = find.text('Explore project');
      final save = find.byTooltip('Save project');
      // A short headline should not reserve empty lines above its summary.
      final title = find.text(_project.title);
      final summary = find.text(_project.shortDescription);
      expect(tester.getTopLeft(summary).dy - tester.getBottomLeft(title).dy,
        closeTo(8, .01));
      final beforeSection = tester.getTopLeft(section);
      final beforeAction = tester.getCenter(action);
      final beforeSave = tester.getCenter(save);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(find.text(longProject.title), findsOneWidget);
      expect(tester.getTopLeft(find.text(longProject.shortDescription)).dy -
        tester.getBottomLeft(find.text(longProject.title)).dy, closeTo(8, .01));
      expect(tester.getTopLeft(section).dy, closeTo(beforeSection.dy, .01));
      expect(tester.getCenter(action).dy, closeTo(beforeAction.dy, .01));
      expect(tester.getCenter(save).dy, closeTo(beforeSave.dy, .01));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(10, 850));
      await mouse.moveTo(tester.getCenter(find.text(longProject.title)));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 12));
      await tester.pumpAndSettle();
      expect(find.text(longProject.title), findsOneWidget);
      await mouse.moveTo(const Offset(10, 850));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(find.text(_project.title), findsOneWidget);
      await mouse.removePointer();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });

  testWidgets('failed feed is not presented as an empty project list', (tester) async {
    final repository = _Repository();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: HomeLatestProjects(
      repository: repository, onBrowse: () {},
    ))));
    repository.pending.completeError(StateError('offline'));
    await tester.pumpAndSettle();
    expect(find.text('Could not load latest projects.'), findsOneWidget);
    expect(find.textContaining('No published projects yet'), findsNothing);
    repository.pending = Completer<HardwareProjectPage>();
    await tester.tap(find.text('Retry'));
    await tester.pump();
    repository.pending.complete(const HardwareProjectPage(items: [], hasMore: false));
    await tester.pumpAndSettle();
    expect(find.textContaining('No published projects yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
