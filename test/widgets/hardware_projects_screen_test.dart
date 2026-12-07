import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/models/hardware_project.dart';
import 'package:engibridge/design_system/widgets/hardware_project_visuals.dart';
import 'package:engibridge/design_system/widgets/engi_workspace_header.dart';
import 'package:engibridge/screens/hardware_projects_screen.dart';
import 'package:engibridge/screens/project_overview_sections.dart';
import 'package:engibridge/services/hardware_projects_repository.dart';

const category = HardwareProjectCategory(id: 1, name: 'Embedded Systems');
const sample = HardwareProject(id: 'project-1', title: 'Arduino robot', type: 'PERSONAL',
  category: category, ownerName: 'Student', shortDescription: 'Real robot');
class FakeProjects extends HardwareProjectsRepository {
  FakeProjects({this.empty = false});
  final bool empty;
  bool lastMine = false;
  String lastQuery = '';
  int? lastCategory;
  @override
  Future<List<HardwareProjectCategory>> categories() async => [category];
  @override
  Future<HardwareProjectPage> page({bool mine = false, int page = 1, String query = '',
    int? categoryId, String? type}) async {
    lastMine = mine;
    lastQuery = query;
    lastCategory = categoryId;
    return HardwareProjectPage(items: empty || mine ? [] : [sample], hasMore: false);
  }
  @override
  Future<HardwareProject> detail(String id, {bool mine = false}) async => sample;
}
void main() {
  test('project parts navigate using the existing marketplace product IDs', () {
    expect(projectPartProductId({'catalogComponentId': 42}), '42');
    expect(projectPartProductId({'marketplaceListingId': 'listing-123'}), 'listing:listing-123');
    expect(projectPartProductId({'componentName': 'Custom motor'}), isNull);
    expect(projectPartProductId({'catalogComponentId': 42, 'marketplaceListingId': 'listing-123'}), isNull);
  });

  testWidgets('wide heading fills its slot and action is separate', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(
      child: SizedBox(width: 760, child: HardwareProjectsHero(onCreate: () {})),
    ))));
    await tester.pumpAndSettle();
    final heading = tester.getRect(find.byType(HardwareProjectsHero));
    final title = tester.getRect(find.text('Hardware Projects'));
    final action = tester.getRect(find.text('Publish a project'));
    expect(heading.width, 760);
    expect(action.left, greaterThan(title.right));
    expect(action.right, lessThanOrEqualTo(heading.right));
    expect(tester.takeException(), isNull);
  });
  testWidgets('narrow heading places action below title', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(
      child: SizedBox(width: 300, child: HardwareProjectsHero(onCreate: () {})),
    ))));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(HardwareProjectsHero)).width, 300);
    expect(tester.getRect(find.text('Publish a project')).top,
      greaterThan(tester.getRect(find.text('Hardware Projects')).bottom));
    expect(tester.takeException(), isNull);
  });
  test('parses typed project data from backend', () {
    final p = HardwareProject.fromJson({
      'id': 'p', 'title': 'Robot', 'type': 'COURSE', 'category': {'id': 1, 'name': 'Embedded Systems'},
      'owner': {'name': 'Student'}, 'estimatedBuildCostIls': '15.50', 'technologies': ['Arduino'],
    });
    expect(p.estimatedBuildCostIls, 15.5);
    expect(p.technologies, ['Arduino']);
    expect(hardwareProjectTypeLabel(p.type), 'Course project');
  });
  test('rejects non-API image URLs', () {
    const p = HardwareProject(id: 'p', title: 'Robot', type: 'COURSE', category: category,
      ownerName: 'Student', coverImageUrl: 'https://example.org/image.png');
    expect(const HardwareProjectsRepository().coverUrl(p), isNull);
  });
  testWidgets('shows real projects and switches to private projects', (tester) async {
    final repo = FakeProjects();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: HardwareProjectsScreen(repository: repo))));
    await tester.pumpAndSettle();
    expect(find.text('Hardware Projects'), findsOneWidget);
    expect(find.text('Arduino robot'), findsOneWidget);
    await tester.tap(find.text('My projects'));
    await tester.pumpAndSettle();
    expect(repo.lastMine, isTrue);
    expect(find.text('No projects yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('engineering field tiles filter and reset the live query', (tester) async {
    final repo = FakeProjects();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: HardwareProjectsScreen(repository: repo))));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Embedded Systems'));
    await tester.tap(find.text('Embedded Systems'));
    await tester.pumpAndSettle();
    expect(repo.lastCategory, 1);
    await tester.ensureVisible(find.text('Reset filters'));
    await tester.tap(find.text('Reset filters'));
    await tester.pumpAndSettle();
    expect(repo.lastCategory, isNull);
    expect(tester.takeException(), isNull);
  });
  testWidgets('projects use the shared workspace search and clear live filters', (tester) async {
    final repo = FakeProjects(empty: true);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: HardwareProjectsScreen(
      repository: repo, displayName: 'Test Student'))));
    await tester.pumpAndSettle();
    expect(find.byType(EngiWorkspaceHeader), findsOneWidget);
    expect(find.text('Welcome, Test'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'CNC');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(repo.lastQuery, 'CNC');
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(repo.lastQuery, '');
    expect(tester.takeException(), isNull);
  });
  testWidgets('search is debounced and empty response is honest', (tester) async {
    final repo = FakeProjects(empty: true);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: HardwareProjectsScreen(repository: repo))));
    await tester.pumpAndSettle();
    expect(find.text('No published projects yet'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'CNC');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(repo.lastQuery, 'CNC');
    expect(find.text('No matching projects'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
