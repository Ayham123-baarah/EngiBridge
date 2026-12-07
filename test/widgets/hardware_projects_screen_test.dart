import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/models/hardware_project.dart';
import 'package:engibridge/design_system/widgets/hardware_project_visuals.dart';
import 'package:engibridge/screens/hardware_projects_screen.dart';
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
  testWidgets('wide project hero fills its slot and separates text from artwork', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(
      child: SizedBox(width: 760, child: HardwareProjectsHero(onCreate: () {})),
    ))));
    await tester.pumpAndSettle();
    final banner = tester.getRect(find.byType(HardwareProjectsHero));
    final art = tester.getRect(find.byKey(const ValueKey('hardware-hero-artwork')));
    final title = tester.getRect(find.text('Hardware Projects'));
    final action = tester.getRect(find.text('Publish a project'));
    expect(banner.width, 760);
    expect(art.left, greaterThan(title.right));
    expect(art.left, greaterThan(action.right));
    expect(art.right, lessThanOrEqualTo(banner.right));
    expect(tester.takeException(), isNull);
  });
  testWidgets('narrow project hero fills its slot without artwork overlap', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(
      child: SizedBox(width: 300, child: HardwareProjectsHero(onCreate: () {})),
    ))));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(HardwareProjectsHero)).width, 300);
    expect(find.byKey(const ValueKey('hardware-hero-artwork')), findsNothing);
    expect(find.text('Publish a project'), findsOneWidget);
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
    await tester.tap(find.text('Reset filters'));
    await tester.pumpAndSettle();
    expect(repo.lastCategory, isNull);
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
