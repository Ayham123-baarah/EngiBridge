import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/models/marketplace_listing.dart';
import 'package:engibridge/screens/account_screen.dart';
import 'package:engibridge/services/marketplace_repository.dart';

class _Repository extends MarketplaceRepository {
  @override
  Future<List<MarketplaceListing>> getMyListings() async => const [
    MarketplaceListing(id: '1', title: 'Test motor', priceIls: 25, quantityAvailable: 1, status: 'approved'),
  ];
}

void main() {
  testWidgets('profile project shortcuts open the shared projects workspace', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1150, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var requests = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: AccountScreen(
      displayName: 'Test member', email: 'member@example.com', role: 'USER',
      onEditName: () async {}, onChangePassword: () {}, onSignOut: () {},
      repository: _Repository(), onOpenMyProjects: () => requests++,
    ))));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'My projects').first);
    await tester.pumpAndSettle();
    expect(requests, 1);
    expect(find.text('Marketplace activity'), findsOneWidget);
    final overviewShortcut = find.widgetWithText(ListTile, 'Manage your own projects and shared projects');
    await tester.ensureVisible(overviewShortcut);
    await tester.tap(overviewShortcut);
    await tester.pumpAndSettle();
    expect(requests, 2);
    expect(find.text('Your published projects, drafts and submissions will appear here once project publishing is available.'), findsNothing);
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
      await tester.ensureVisible(find.text('Manage listings'));
      await tester.tap(find.text('Manage listings'));
      await tester.pumpAndSettle();
      expect(find.text('Test motor'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
