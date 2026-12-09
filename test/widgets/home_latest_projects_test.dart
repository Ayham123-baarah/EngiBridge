import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/models/hardware_project.dart';
import 'package:engibridge/screens/home_latest_projects.dart';
import 'package:engibridge/services/hardware_projects_repository.dart';
import 'package:engibridge/services/project_favorites_store.dart';

const _project = HardwareProject(id: 'project-1', title: 'Dual Head Synchronized CNC Machine',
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
    expect(query, 'Dual Head Synchronized CNC Machine');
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
    expect(find.text('Featured project'), findsOneWidget);
    expect(find.textContaining('No published projects yet'), findsNothing);
    repository.pending.complete(const HardwareProjectPage(items: [_project], hasMore: false));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-project-project-1')), findsOneWidget);
    expect(find.text('Dual Head Synchronized CNC Machine'), findsOneWidget);
    expect(find.byTooltip('Next project'), findsNothing);
    // A single project still has visual hover motion even without autoplay.
    final showcase = find.byKey(const ValueKey('home-project-showcase-hover'));
    final lift = find.descendant(of: showcase, matching: find.byWidgetPredicate(
      (widget) => widget is Transform && !widget.transformHitTests,
    ));
    expect(tester.widget<Transform>(lift).transform.storage[13], 0);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(10, 850));
    await mouse.moveTo(tester.getCenter(find.text('Dual Head Synchronized CNC Machine')));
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
    await tester.tap(find.byTooltip('Refresh featured project'));
    await tester.pump();
    expect(find.text('Dual Head Synchronized CNC Machine'), findsOneWidget);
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
    expect(find.text('Dual Head Synchronized CNC Machine'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('featured CNC stays pinned across time, refresh and navigation', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = _Repository();
    const other = HardwareProject(id: 'new-project', title: 'Echo Vision',
      type: 'GRADUATION', ownerName: 'Engineer',
      category: HardwareProjectCategory(id: 2, name: 'AI'),
      shortDescription: 'An automated recycling system');
    HardwareProject? opened;
    Widget app(bool active) => MaterialApp(home: Scaffold(
      body: SingleChildScrollView(child: Column(children: [
        HomeLatestProjects(repository: repository, active: active,
          onBrowse: () {}, onOpenProject: (project) => opened = project),
        const Text('Following section'),
      ])),
    ));
    await tester.pumpWidget(app(true));
    repository.pending.complete(const HardwareProjectPage(
      items: [other, _project], hasMore: false));
    await tester.pumpAndSettle();
    expect(find.text(_project.title), findsOneWidget);
    expect(find.text(other.title), findsNothing);
    expect(find.byKey(const ValueKey('home-project-overlay-controls')), findsNothing);
    final before = tester.getTopLeft(find.text('Following section'));
    await tester.pump(const Duration(seconds: 60));
    await tester.pumpAndSettle();
    expect(find.text(_project.title), findsOneWidget);
    expect(tester.getTopLeft(find.text('Following section')), before);
    await tester.pumpWidget(app(false));
    await tester.pumpWidget(app(true));
    await tester.pumpAndSettle();
    expect(find.text(_project.title), findsOneWidget);
    repository.pending = Completer<HardwareProjectPage>();
    await tester.tap(find.byTooltip('Refresh featured project'));
    await tester.pump();
    repository.pending.complete(const HardwareProjectPage(
      items: [_project, other], hasMore: false));
    await tester.pumpAndSettle();
    expect(find.text(_project.title), findsOneWidget);
    await tester.tap(find.text('Explore project'));
    await tester.pumpAndSettle();
    expect(opened?.id, _project.id);
    expect(tester.takeException(), isNull);
    // If the pinned project is no longer published, never show a different one.
    repository.pending = Completer<HardwareProjectPage>();
    await tester.tap(find.byTooltip('Refresh featured project'));
    await tester.pump();
    repository.pending.complete(const HardwareProjectPage(
      items: [other], hasMore: false));
    await tester.pumpAndSettle();
    expect(find.text(other.title), findsNothing);
    expect(find.text(_project.title), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('failed feed is not presented as an empty project list', (tester) async {
    final repository = _Repository();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: HomeLatestProjects(
      repository: repository, onBrowse: () {},
    ))));
    repository.pending.completeError(StateError('offline'));
    await tester.pumpAndSettle();
    expect(find.text('Could not load featured project.'), findsOneWidget);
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
