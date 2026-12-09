import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/models/hardware_project.dart';
import 'package:engibridge/models/profile_identity.dart';
import 'package:engibridge/screens/profile_portfolio_listings.dart';
import 'package:engibridge/design_system/widgets/engi_product_card.dart';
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
    ] : [_project('second', 'Robot arm')], hasMore: !empty && page == 1, categoryCounts: page == 1 ? {1: empty ? 0 : 2} : null);
  }
}

class _CoauthorPortfolioRepository extends HardwareProjectsRepository {
  bool accepted = true;

  HardwareProject get shared => HardwareProject.fromJson({
    'id': 'shared-cnc',
    'title': 'Shared CNC machine',
    'type': 'GRADUATION',
    'category': {'id': 1, 'name': 'Robotics'},
    'owner': {'id': 'primary-owner', 'name': 'Project owner'},
    'members': [
      if (accepted) {'user': {'id': 'member', 'name': 'Co-author'}},
    ],
  });

  @override
  Future<HardwareProjectPage> ownerPublishedPage(String ownerId, {int page = 1}) async {
    expect(ownerId, 'member');
    return HardwareProjectPage(
      items: [
        shared,
        _project('unrelated', 'Unrelated project', owner: 'other'),
        const HardwareProject(id: 'draft-shared', title: 'Unpublished team project',
          type: 'GRADUATION', category: _category, ownerName: 'Engineer',
          ownerId: 'primary-owner', status: 'DRAFT',
          members: [ProjectTeamMember(id: 'member', name: 'Co-author')]),
      ],
      hasMore: false, categoryCounts: {1: accepted ? 1 : 0},
    );
  }
}

void main() {
  testWidgets('accepted co-author sees the original published project and refresh removes ended membership',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1100, 1050));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repository = _CoauthorPortfolioRepository();
      HardwareProject? opened;
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
        child: ProfilePublishedProjects(ownerId: 'member', repository: repository,
          onOpen: (p) => opened = p)))));
      await tester.pumpAndSettle();
      expect(find.text('Published projects (1)'), findsOneWidget);
      expect(find.text('Shared CNC machine'), findsOneWidget);
      expect(find.text('No published projects yet.'), findsNothing);
      expect(find.text('Unrelated project'), findsNothing);
      expect(find.text('Unpublished team project'), findsNothing);
      await tester.tap(find.text('Shared CNC machine'));
      await tester.pumpAndSettle();
      expect(opened?.id, 'shared-cnc');
      expect(opened?.ownerId, 'primary-owner');
      repository.accepted = false;
      await tester.tap(find.byTooltip('Refresh published projects'));
      await tester.pumpAndSettle();
      expect(find.text('Published projects (0)'), findsOneWidget);
      expect(find.text('Shared CNC machine'), findsNothing);
      expect(find.text('No published projects yet.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

  testWidgets('portfolio tabs retain the loaded projects and show real totals and listing cards', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1100, 1050));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = _PortfolioRepository();
    String? opened;
    int refreshes = 0;
    const profile = ProfileIdentity(id: 'member', name: 'Engineer', listings: [
      {'id': 'listing1', 'title': 'Motor driver', 'categoryName': 'Motor Drivers',
        'priceIls': 50, 'itemCondition': 'used'},
    ]);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: ProfilePublishedProjects(ownerId: 'member', repository: repository,
        listingCount: 1, headerBuilder: (count, selectTab) => ProfilePortfolioStats(
          projectCount: count, listingCount: 1, onProjects: () => selectTab(0), onListings: () => selectTab(1)),
        listings: ProfilePortfolioListings(profile: profile, onOpen: (id) => opened = id,
          onRefresh: () => refreshes++),
      )))));
    await tester.pumpAndSettle();
    expect(find.text('Projects (2)'), findsOneWidget);
    expect(find.text('CNC machine'), findsOneWidget);
    await tester.tap(find.text('Available listings'));
    await tester.pumpAndSettle();
    expect(find.byType(EngiProductCard), findsOneWidget);
    expect(find.text('CNC machine'), findsNothing);
    await tester.tap(find.byTooltip('Refresh published listings'));
    expect(refreshes, 1);
    await tester.tap(find.byTooltip('Quick view'));
    await tester.pumpAndSettle();
    expect(find.text('View full details'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Motor driver'));
    await tester.pumpAndSettle();
    expect(opened, 'listing1');
    await tester.tap(find.text('Published projects'));
    await tester.pumpAndSettle();
    expect(find.text('CNC machine'), findsOneWidget);
    expect(repository.pages, [1]);
  });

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
