import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/widgets/engi_context_search.dart';
import 'package:engibridge/models/hardware_project.dart';
import 'package:engibridge/screens/hardware_projects_screen.dart';
import 'package:engibridge/services/hardware_projects_repository.dart';

class _Projects extends HardwareProjectsRepository {
  static const boards = HardwareProjectCategory(id: 1, name: 'Embedded Systems');
  static const motors = HardwareProjectCategory(id: 2, name: 'Robotics');
  @override
  Future<List<HardwareProjectCategory>> categories() async => [boards, motors];
  @override
  Future<Set<String>> savedIds() async => {};
  @override
  Future<HardwareProjectPage> page({bool mine = false, int page = 1,
      String query = '', int? categoryId, String? type}) async =>
    HardwareProjectPage(items: [
      HardwareProject(id: 'published', title: 'Published build', type: 'PERSONAL',
        category: boards, ownerName: 'Owner', status: mine ? 'APPROVED' : null),
      if (mine) const HardwareProject(id: 'draft', title: 'Draft build',
        type: 'COURSE', category: boards, ownerName: 'Owner', status: 'DRAFT'),
    ], hasMore: false, categoryCounts: {1: mine ? 2 : 1, 2: 0});
  @override
  Future<HardwareProjectPage> savedPage({int page = 1, String query = '',
      int? categoryId, String? type}) async =>
    const HardwareProjectPage(items: [], hasMore: false, categoryCounts: {});
}

void main() {
  testWidgets('compact project tabs show status filters and useful saved empty state', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final binding = EngiContextSearch('Search projects...');
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: HardwareProjectsScreen(repository: _Projects(), enableSaved: true, headerSearch: binding),
    )));
    await tester.pumpAndSettle();
    expect(find.text('ENGINEERING COMMUNITY'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Published build'), findsOneWidget);
    final grid = tester.widget<GridView>(find.byType(GridView));
    expect((grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount).crossAxisCount, 3);
    await tester.tap(find.text('My projects'));
    await tester.pumpAndSettle();
    expect(binding.value, 'Search my projects...');
    expect(find.text('Robotics'), findsNothing);
    expect(find.text('Draft build'), findsOneWidget);
    final published = find.byKey(const ValueKey('project-status-APPROVED'));
    await tester.tap(published);
    await tester.pumpAndSettle();
    expect(find.text('Published build'), findsOneWidget);
    expect(find.text('Draft build'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('project-status-all')));
    await tester.pumpAndSettle();
    expect(find.text('Draft build'), findsOneWidget);
    await tester.tap(find.text('Saved'));
    await tester.pumpAndSettle();
    expect(binding.value, 'Search saved projects...');
    expect(find.text('Engineering fields'), findsNothing);
    expect(find.text('No saved projects yet.'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Explore projects'));
    await tester.pumpAndSettle();
    expect(find.text('Published build'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    binding.dispose();
  });
}
