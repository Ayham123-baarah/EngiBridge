import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/models/hardware_project.dart';
import 'package:engibridge/screens/profile_published_projects.dart';
import 'package:engibridge/services/hardware_projects_repository.dart';

const _category = HardwareProjectCategory(id: 1, name: 'Robotics');
HardwareProject _project(String id, String title, {String owner = 'member', String? status}) =>
  HardwareProject(id: id, title: title, type: 'PERSONAL', category: _category,
    ownerName: 'Engineer', ownerId: owner, status: status, shortDescription: 'A real hardware build');

class _PortfolioRepository extends HardwareProjectsRepository {
  final pages = <int>[];
  bool fail = false, empty = false;

  @override
  Future<HardwareProjectPage> ownerPublishedPage(String ownerId, {int page = 1}) async {
    expect(ownerId, 'member');
    pages.add(page);
    if (fail) throw StateError('offline');
    return HardwareProjectPage(items: empty ? [] : page == 1 ? [
      _project('first', 'CNC machine'),
      _project('other', 'Other member project', owner: 'other'),
      _project('draft', 'Private draft', status: 'DRAFT'),
    ] : [_project('second', 'Robot arm')], hasMore: !empty && page == 1);
  }
}

void main() {
  testWidgets('portfolio shows only public owner projects and can open and paginate', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1100, 1050));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = _PortfolioRepository();
    HardwareProject? opened;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: ProfilePublishedProjects(ownerId: 'member', repository: repository,
        onOpen: (p) => opened = p)))));
    await tester.pumpAndSettle();
    expect(find.text('CNC machine'), findsOneWidget);
    expect(find.text('Private draft'), findsNothing);
    expect(find.text('Other member project'), findsNothing);
    await tester.tap(find.text('CNC machine'));
    await tester.pumpAndSettle();
    expect(opened?.id, 'first');
    await tester.tap(find.text('Load more projects'));
    await tester.pumpAndSettle();
    expect(repository.pages, [1, 2]);
    expect(find.text('CNC machine'), findsOneWidget);
    expect(find.text('Robot arm'), findsOneWidget);
    expect(find.text('Load more projects'), findsNothing);
  });

  testWidgets('portfolio distinguishes a failed request from an empty portfolio', (tester) async {
    final repository = _PortfolioRepository()..fail = true;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: ProfilePublishedProjects(ownerId: 'member', repository: repository)))));
    await tester.pumpAndSettle();
    expect(find.text('No published projects yet.'), findsNothing);
    repository.fail = false;
    repository.empty = true;
    await tester.tap(find.text('Could not load projects. Retry'));
    await tester.pumpAndSettle();
    expect(find.text('No published projects yet.'), findsOneWidget);
  });
}
