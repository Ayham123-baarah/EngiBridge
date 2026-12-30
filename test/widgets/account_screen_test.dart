import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/models/marketplace_listing.dart';
import 'package:engibridge/screens/account_screen.dart';
import 'package:engibridge/services/marketplace_repository.dart';
import 'package:engibridge/services/hardware_projects_repository.dart';
import 'package:engibridge/models/hardware_project.dart';
import 'package:engibridge/design_system/widgets/engi_workspace_header.dart';

class _Repository extends MarketplaceRepository {
  @override
  Future<List<MarketplaceListing>> getMyListings() async => const [
    MarketplaceListing(id: '1', title: 'Test motor', priceIls: 25, quantityAvailable: 1, status: 'approved'),
  ];
}

class _Projects extends HardwareProjectsRepository {
  int requests = 0;
  static const category = HardwareProjectCategory(id: 1, name: 'Robotics');
  @override
  Future<List<HardwareProjectCategory>> categories() async => [category];

  @override
  Future<HardwareProjectPage> page({bool mine = false, int page = 1,
    String query = '', int? categoryId, String? type}) async {
    expect(mine, isTrue);
    requests++;
    return const HardwareProjectPage(items: [
      HardwareProject(id: 'draft', title: 'Owned draft', type: 'PERSONAL',
        category: category, ownerName: 'Test member', status: 'DRAFT', revision: 1),
      HardwareProject(id: 'shared', title: 'Shared CNC', type: 'GRADUATION',
        category: category, ownerName: 'Another member', status: 'APPROVED',
        canManage: false, revision: 2),
    ], hasMore: false);
  }
}

void main() {
  testWidgets('profile projects stay in the account and reuse the owner workspace',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1150, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repo = _Projects();
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: AccountScreen(
        displayName: 'Test member', email: 'member@example.com', role: 'USER',
        onEditName: () async {}, onChangePassword: () {}, onSignOut: () {},
        repository: _Repository(), projectsRepository: repo,
      ))));
      await tester.pumpAndSettle();
      expect(repo.requests, 0);
      await tester.tap(find.widgetWithText(ListTile, 'My projects').first);
      await tester.pumpAndSettle();
      expect(find.text('My profile'), findsOneWidget);
      expect(find.text('MY WORKSPACE'), findsOneWidget);
      expect(find.text('Owned draft'), findsOneWidget);
      expect(find.text('Shared CNC'), findsOneWidget);
      expect(find.byTooltip('Manage project'), findsOneWidget);
      expect(find.byType(EngiWorkspaceHeader), findsNothing);
      expect(find.text('Explore projects'), findsNothing);
      expect(find.text('Marketplace activity'), findsNothing);
      expect(repo.requests, 1);
      await tester.tap(find.widgetWithText(ListTile, 'Overview'));
      await tester.pumpAndSettle();
      expect(find.text('Your workspace'), findsNothing);
      expect(find.widgetWithText(ListTile, 'My projects'), findsOneWidget);
      await tester.tap(find.widgetWithText(ListTile, 'My projects'));
      await tester.pumpAndSettle();
      expect(find.text('My profile'), findsOneWidget);
      expect(find.text('Shared CNC'), findsOneWidget);
      expect(repo.requests, 1);
      expect(tester.takeException(), isNull);
    });

  for (final width in [360.0, 1150.0]) {
    testWidgets('account overview and real listings at width $width', (tester) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: AccountScreen(
        displayName: 'Test member', email: 'member@example.com', role: 'USER',
        onEditName: () async {}, onChangePassword: () {}, onSignOut: () {},
        repository: _Repository(),
      ))));
      await tester.pumpAndSettle();
      expect(find.text('Test member'), findsNWidgets(2));
      expect(find.text('Published'), findsOneWidget);
      expect(find.text('Manage listings'), findsNothing);
      final listings = find.text('My listings');
      expect(listings, findsOneWidget);
      await tester.ensureVisible(listings);
      await tester.tap(listings);
      await tester.pumpAndSettle();
      expect(find.text('Test motor'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
