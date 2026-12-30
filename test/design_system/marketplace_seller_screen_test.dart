import 'dart:async';
import 'dart:convert';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/screens/marketplace_screen.dart';
import 'package:engibridge/screens/components_screen.dart';
import 'package:engibridge/services/auth_session.dart';
import 'package:engibridge/services/favorites_store.dart';
import 'package:engibridge/design_system/widgets/engi_workspace_header.dart';
import 'package:engibridge/design_system/widgets/engi_browse_layout.dart';
import 'package:engibridge/models/marketplace_listing.dart';
import 'package:engibridge/models/listing_photo.dart';
import 'package:engibridge/models/listing_category.dart';
import 'package:engibridge/services/marketplace_repository.dart';

class _Repository extends MarketplaceRepository {
  int calls = 0;
  int editCalls = 0;
  bool sold = false;
  bool removed = false;
  MarketplaceListing? submitted;
  String? submittedDescription;
  String? submittedCondition;
  List<String> submittedPhotos = [];
  List<String> submittedSpecifications = [];
  int? submittedCategory;
  int? submittedSubcategory;
  @override
  Future<List<ListingCategory>> getCategories() async => const [
    ListingCategory(1, 'Boards', [ListingSubcategory(11, 'Development boards')]),
    ListingCategory(2, 'Motors', [ListingSubcategory(21, 'DC motors')]),
    ListingCategory(3, 'Other parts', []),
  ];
  @override
  Future<List<MarketplaceListing>> getMyListings() async => [
    if (!removed) MarketplaceListing(id: 'a', title: 'Arduino Uno', priceIls: 40,
      quantityAvailable: sold ? 0 : 2, status: editCalls == 0 && calls == 0 ? 'approved' : 'pending',
      availability: sold ? 'sold' : 'available', revision: 1,
      description: 'Working development board', categoryId: 1, subcategoryId: 11,
      imageUrls: const ['/marketplace/a/private-images/photo.webp'],
      specifications: const ['Voltage: 5 V', 'Model: Uno']),
    MarketplaceListing(id: 'b', title: 'Rejected motor', priceIls: 20,
      quantityAvailable: 1, status: 'rejected', rejectionReason: 'Needs more detail'),
  ];

  @override
  Future<void> editListing({required MarketplaceListing listing,
    required String title, required String description, required String priceIls,
    required int quantityAvailable, required String itemCondition, required int categoryId,
    int? subcategoryId, required List<String> retainedImageUrls,
    List<ListingPhoto> photos = const [],
    List<String> specifications = const [],
    List<int>? photoOrder,
  }) async {
    editCalls++;
    submittedSpecifications = List.of(specifications);
    submittedDescription = description;
    submittedCategory = categoryId;
  }

  @override
  Future<void> markSold(MarketplaceListing listing) async { sold = true; }

  @override
  Future<void> archiveListing(MarketplaceListing listing) async { removed = true; }

  @override
  Future<MarketplaceListing> createListing({
    required String title, required String description, required String priceIls,
    required int quantityAvailable, required String itemCondition,
    required int categoryId, int? subcategoryId,
    List<ListingPhoto> photos = const [],
    List<String> specifications = const [],
    List<int>? photoOrder,
  }) async {
    calls++;
    submittedSpecifications = List.of(specifications);
    submittedCategory = categoryId;
    submittedSubcategory = subcategoryId;
    submittedDescription = description;
    submittedCondition = itemCondition;
    submittedPhotos = photos.map((photo) => photo.name).toList();
    return submitted = MarketplaceListing(id: 'new', title: title,
      priceIls: num.parse(priceIls), quantityAvailable: quantityAvailable,
      status: 'pending');
  }
}

Future<void> chooseCategory(WidgetTester tester, {bool switchCategory = false}) async {
  Future<void> choose(Finder field, String option) async {
    await tester.ensureVisible(field);
    await tester.pumpAndSettle();
    await tester.tap(field);
    await tester.pumpAndSettle();
    await tester.tap(find.text(option).last);
    await tester.pumpAndSettle();
  }
  final category = find.byKey(const ValueKey('listing-category'));
  await choose(category, 'Boards');
  await choose(find.byKey(const ValueKey('listing-subcategory-1')), 'Development boards');
  if (switchCategory) {
    await choose(category, 'Motors');
    final sub = find.byKey(const ValueKey('listing-subcategory-2'));
    expect(find.byKey(const ValueKey('listing-subcategory-1')), findsNothing);
    await choose(sub, 'DC motors');
  }
}

Finder listingCard(String title) => find.ancestor(
  of: find.text(title), matching: find.byType(EngiBrowseCard),
);

Future<void> openListingMenu(WidgetTester tester, String title) async {
  final card = listingCard(title);
  expect(card, findsOneWidget);
  final menu = find.descendant(of: card, matching: find.byTooltip('Manage listing'));
  expect(menu, findsOneWidget);
  await tester.ensureVisible(menu);
  await tester.pumpAndSettle();
  await tester.tap(menu);
  await tester.pumpAndSettle();
}

Future<void> selectListingAction(WidgetTester tester, String title, String action) async {
  await openListingMenu(tester, title);
  final option = find.widgetWithText(PopupMenuItem<String>, action);
  expect(option, findsOneWidget);
  await tester.tap(option);
  await tester.pumpAndSettle();
}

class _CatalogApi extends AuthApi {
  @override
  Future<Map<String, dynamic>> request(String method, String route, {
    Map<String, dynamic>? body, String? accessToken,
  }) async => {
    'items': route == '/catalog/categories'
      ? [{'id': 1, 'name': 'Boards', 'sortOrder': 1},
         {'id': 2, 'name': 'Motors', 'sortOrder': 2}]
      : <Map<String, dynamic>>[],
  };
}

class _FavoriteSession extends AuthSession {
  final saved = <String>{'catalog:10', 'listing:student-1'};

  @override
  Future<Map<String, dynamic>> authorizedRequest(String method, String path, {
    Map<String, dynamic>? body,
  }) async {
    if (method == 'PUT') {
      final key = '${body!['kind']}:${body['id']}';
      if (body['saved'] == true) {
        saved.add(key);
      } else {
        saved.remove(key);
      }
    }
    return {'items': [
      for (final key in saved)
        {'kind': key.split(':').first, 'id': key.split(':').last},
    ]};
  }
}

class _FavoritesCatalogApi extends _CatalogApi {
  @override
  Future<Map<String, dynamic>> request(String method, String route, {
    Map<String, dynamic>? body, String? accessToken,
  }) async {
    if (route == '/catalog/components') {
      return {'items': [
        {'id': 10, 'name': 'Saved board', 'categoryId': 1, 'priceNis': 40},
        {'id': 11, 'name': 'Unsaved board', 'categoryId': 1, 'priceNis': 30},
      ]};
    }
    if (route == '/marketplace/approved') {
      return {'items': [
        {'id': 'student-1', 'title': 'Saved motor', 'categoryId': 2,
          'priceIls': 25, 'imageUrls': <String>[], 'itemCondition': 'used',
          'seller': {'name': 'Student'}},
      ]};
    }
    return super.request(method, route, body: body, accessToken: accessToken);
  }
}

class _SlowCatalogApi extends _FavoritesCatalogApi {
  int catalogRequests = 0;
  Completer<void>? pending;
  @override
  Future<Map<String, dynamic>> request(String method, String route, {
    Map<String, dynamic>? body, String? accessToken,
  }) async {
    if (route == '/catalog/components') {
      catalogRequests++;
      if (pending != null) await pending!.future;
    }
    return super.request(method, route, body: body, accessToken: accessToken);
  }
}

void main() {
  testWidgets('marketplace keeps its header during first load and cards during refresh', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = _SlowCatalogApi()..pending = Completer<void>();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ComponentsScreen(api: api,
      marketplaceRepository: _Repository(), onOpenFavorites: () {}))));
    await tester.pump();
    expect(find.byType(EngiWorkspaceHeader), findsOneWidget);
    expect(find.byType(EngiBrowseTabs), findsOneWidget);
    expect(find.text('Marketplace'), findsOneWidget);
    expect(find.text('Saved board'), findsNothing);
    api.pending!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Saved board'), findsOneWidget);
    expect(api.catalogRequests, 1);
    await tester.tap(find.text('My listings'));
    await tester.pumpAndSettle();
    expect(find.text('Arduino Uno'), findsOneWidget);
    await tester.tap(find.text('Explore components'));
    await tester.pumpAndSettle();
    expect(api.catalogRequests, 1);
    api.pending = Completer<void>();
    await tester.tap(find.byTooltip('Refresh marketplace'));
    await tester.pump();
    expect(find.text('Marketplace'), findsOneWidget);
    expect(find.text('Saved board'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    api.pending!.complete();
    await tester.pumpAndSettle();
    expect(api.catalogRequests, 2);
    expect(find.text('Saved board'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });


  testWidgets('Favorites stays in marketplace and updates categories on removal', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final session = _FavoriteSession();
    final store = FavoritesStore(session);
    addTearDown(() { store.dispose(); session.dispose(); });
    var redirected = false;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ComponentsScreen(
      api: _FavoritesCatalogApi(), favorites: store,
      onOpenFavorites: () => redirected = true,
    ))));
    await tester.pumpAndSettle();
    final headingBefore = tester.getTopLeft(find.text('Marketplace'));
    final tabsBefore = tester.getRect(find.byType(EngiBrowseTabs));
    await tester.tap(find.text('Favorites'));
    await tester.pumpAndSettle();
    expect(redirected, isFalse);
    expect(tester.getTopLeft(find.text('Marketplace')), headingBefore);
    expect(tester.getRect(find.byType(EngiBrowseTabs)), tabsBefore);
    expect(tester.widget<EngiBrowseTabs>(find.byType(EngiBrowseTabs)).selectedIndex, 2);
    expect(find.text('Saved board'), findsOneWidget);
    expect(find.text('Saved motor'), findsOneWidget);
    expect(find.text('Unsaved board'), findsNothing);
    final boards = find.widgetWithText(EngiBrowseCategoryTile, 'Boards');
    expect(find.descendant(of: boards, matching: find.text('1')), findsOneWidget);
    await tester.tap(boards);
    await tester.pumpAndSettle();
    expect(find.text('Saved motor'), findsNothing);
    await tester.enterText(find.byType(TextField), 'no-such-component');
    await tester.pumpAndSettle();
    expect(find.text('No matching favorites.'), findsOneWidget);
    await tester.tap(find.text('Reset filters'));
    await tester.pumpAndSettle();
    expect(find.text('Saved motor'), findsOneWidget);
    final board = listingCard('Saved board');
    await tester.tap(find.descendant(of: board, matching: find.byTooltip('Remove from favorites')));
    await tester.pumpAndSettle();
    expect(store.contains('catalog:10'), isFalse);
    expect(find.text('Saved board'), findsNothing);
    expect(find.descendant(of: boards, matching: find.text('0')), findsOneWidget);
    await tester.tap(find.byTooltip('Remove from favorites'));
    await tester.pumpAndSettle();
    expect(store.keys, isEmpty);
    expect(find.text('No favorite components yet.'), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(EngiBrowseTabs),
      matching: find.text('Explore components')));
    await tester.pumpAndSettle();
    expect(find.text('Unsaved board'), findsOneWidget);
    expect(find.text('Saved board'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });


  testWidgets('My listings stays inside marketplace and filters real owner results', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = _Repository();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ComponentsScreen(
      api: _CatalogApi(), marketplaceRepository: repository,
      onOpenFavorites: () {},
    ))));
    await tester.pumpAndSettle();
    final headingBefore = tester.getTopLeft(find.text('Marketplace'));
    final tabsBefore = tester.getRect(find.byType(EngiBrowseTabs));
    await tester.tap(find.text('My listings'));
    await tester.pumpAndSettle();
    expect(find.byType(AppBar), findsNothing);
    expect(find.byType(EngiWorkspaceHeader), findsOneWidget);
    expect(tester.getTopLeft(find.text('Marketplace')), headingBefore);
    expect(tester.getRect(find.byType(EngiBrowseTabs)), tabsBefore);
    expect(tester.widget<EngiBrowseTabs>(find.byType(EngiBrowseTabs)).selectedIndex, 1);
    expect(find.text('Your listings'), findsOneWidget);
    expect(find.text('Arduino Uno'), findsOneWidget);
    expect(find.text('Rejected motor'), findsOneWidget);
    final sidebar = find.byType(EngiBrowseSidebar);
    final boards = find.widgetWithText(EngiBrowseCategoryTile, 'Boards');
    expect(find.descendant(of: boards, matching: find.text('1')), findsOneWidget);
    await tester.tap(boards);
    await tester.pumpAndSettle();
    expect(find.text('Arduino Uno'), findsOneWidget);
    expect(find.text('Rejected motor'), findsNothing);
    await tester.tap(find.descendant(of: sidebar, matching: find.text('All components')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Rejected motor');
    await tester.pumpAndSettle();
    expect(find.text('Arduino Uno'), findsNothing);
    expect(listingCard('Rejected motor'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rejected (1)').last);
    await tester.pumpAndSettle();
    expect(find.text('Arduino Uno'), findsNothing);
    await openListingMenu(tester, 'Rejected motor');
    expect(find.text('Preview listing'), findsNothing);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    final details = find.descendant(of: listingCard('Rejected motor'), matching: find.text('Details'));
    await tester.ensureVisible(details);
    await tester.tap(details);
    await tester.pumpAndSettle();
    expect(find.text('Needs more detail'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Explore components'));
    await tester.pumpAndSettle();
    expect(tester.widget<EngiBrowseTabs>(find.byType(EngiBrowseTabs)).selectedIndex, 0);
    expect(find.text('All products'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final width in [320.0, 1100.0]) {
    testWidgets('selling form fits $width and validates before submit', (tester) async {
      tester.view.physicalSize = Size(width, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repository = _Repository();
      final png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jR2QAAAAASUVORK5CYII=');
      await tester.pumpWidget(MaterialApp(home: CreateListingPage(repository: repository,
        onCancel: () {}, onSubmitted: (_) {}, pickFiles: () async => [XFile.fromData(png, path: 'test.png')])));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(tester.takeException(), isNull, reason: 'Initial seller form layout');
      final submit = find.widgetWithText(FilledButton, 'Submit for review');
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      expect(submit.hitTestable(), findsOneWidget);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(repository.calls, 0);
      expect(find.text('Use 5–120 characters'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'Validation error layout');
      await chooseCategory(tester, switchCategory: true);
      final fields = find.byType(TextFormField);
      await tester.ensureVisible(fields.at(0));
      await tester.enterText(fields.at(0), 'Arduino Uno R3');
      await tester.pumpAndSettle();
      await tester.ensureVisible(fields.at(1));
      await tester.enterText(fields.at(1), 'A working development board.');
      await tester.pumpAndSettle();
      await tester.ensureVisible(fields.at(2));
      await tester.enterText(fields.at(2), '45');
      // EditableText can schedule a caret-reveal scroll after text entry.
      // Settle it before scrolling to and tapping the actual submit button.
      await tester.pumpAndSettle();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      expect(submit.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'Completed form layout');
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(repository.calls, 0);
      expect(find.text('Add at least one photo.'), findsWidgets);
      expect(find.byIcon(Icons.add_photo_alternate_outlined), findsOneWidget);
      await tester.ensureVisible(find.text('Add photos'));
      await tester.tap(find.text('Add photos'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(repository.calls, 1);
      expect(repository.submitted?.title, 'Arduino Uno R3');
      expect(repository.submitted?.priceIls, 45);
      expect(repository.submitted?.quantityAvailable, 1);
      expect(repository.submittedDescription, 'A working development board.');
      expect(repository.submittedCondition, 'used');
      expect(repository.submittedCategory, 2);
      expect(repository.submittedSubcategory, 21);
      expect(repository.submittedPhotos, ['test.png']);
      expect(tester.takeException(), isNull, reason: 'Listings layout after submission');
    });
  }

  testWidgets('photo selection, cover ordering and removal reach the repository', (tester) async {
    tester.view.physicalSize = const Size(1100, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _Repository();
    final png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jR2QAAAAASUVORK5CYII=');
    final files = ['first.png', 'second.png', 'third.png']
      .map((name) => XFile.fromData(png, path: name, name: name, mimeType: 'image/png')).toList();
    // On dart:io, XFile.name is derived from path, not the name argument.
    expect(files.map((file) => file.name), ['first.png', 'second.png', 'third.png']);
    await tester.pumpWidget(MaterialApp(home: CreateListingPage(
      repository: repository, onSubmitted: (_) {}, onCancel: () {},
      pickFiles: () async => files,
    )));
    Future<void> tapVisible(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }
    await tester.pumpAndSettle();
    await tapVisible(find.text('Add photos'));
    expect(find.text('3/5 · Photos up to 25 MiB each'), findsOneWidget);
    await tapVisible(find.text('Set as cover').first);
    await tapVisible(find.byTooltip('Remove photo 3'));
    expect(find.text('2/5 · Photos up to 25 MiB each'), findsOneWidget);
    await chooseCategory(tester);
    final fields = find.byType(TextFormField);
    for (final entry in [(0, 'Arduino Uno R3'), (1, 'Working development board'), (2, '45')]) {
      await tester.ensureVisible(fields.at(entry.$1));
      await tester.enterText(fields.at(entry.$1), entry.$2);
      await tester.pumpAndSettle();
    }
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tapVisible(find.widgetWithText(FilledButton, 'Submit for review'));
    expect(repository.calls, 1);
    expect(repository.submittedPhotos, ['second.png', 'first.png']);
    expect(repository.submittedSpecifications, isEmpty);
    expect(repository.submittedCategory, 1);
    expect(repository.submittedSubcategory, 11);
    expect(tester.takeException(), isNull);
  });

  testWidgets('seller can edit a listing using prefilled form', (tester) async {
    tester.view.physicalSize = const Size(1100, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _Repository();
    await tester.pumpWidget(MaterialApp(home: MarketplaceScreen(repository: repository)));
    await tester.pumpAndSettle();
    await selectListingAction(tester, 'Arduino Uno', 'Edit');
    expect(find.text('Edit your listing'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Arduino Uno'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Voltage'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, '5 V'), findsOneWidget);
    final add = find.widgetWithText(OutlinedButton, 'Add specification');
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();
    final names = find.widgetWithText(TextFormField, 'Specification');
    final values = find.widgetWithText(TextFormField, 'Value');
    await tester.ensureVisible(names.last);
    await tester.enterText(names.last, 'Current');
    await tester.pumpAndSettle();
    await tester.ensureVisible(values.last);
    await tester.enterText(values.last, '2 A');
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    final submit = find.widgetWithText(FilledButton, 'Save and submit for review');
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(repository.editCalls, 1);
    expect(repository.submittedSpecifications, ['Voltage: 5 V', 'Model: Uno', 'Current: 2 A']);
    expect(repository.submittedCategory, 1);
    expect(find.text('Pending review'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sold and remove actions confirm and refresh status', (tester) async {
    tester.view.physicalSize = const Size(1100, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _Repository();
    await tester.pumpWidget(MaterialApp(home: MarketplaceScreen(repository: repository)));
    await tester.pumpAndSettle();
    await selectListingAction(tester, 'Arduino Uno', 'Mark as sold');
    expect(find.text('Mark as sold?'), findsOneWidget);
    expect(repository.sold, isFalse);
    await tester.tap(find.widgetWithText(FilledButton, 'Mark as sold'));
    await tester.pumpAndSettle();
    expect(repository.sold, isTrue);
    expect(find.descendant(of: listingCard('Arduino Uno'), matching: find.text('Sold')), findsOneWidget);
    await openListingMenu(tester, 'Arduino Uno');
    expect(find.widgetWithText(PopupMenuItem<String>, 'Mark as sold'), findsNothing);
    await tester.tap(find.widgetWithText(PopupMenuItem<String>, 'Remove'));
    await tester.pumpAndSettle();
    expect(find.text('Remove listing?'), findsOneWidget);
    expect(repository.removed, isFalse);
    await tester.tap(find.widgetWithText(FilledButton, 'Remove listing'));
    await tester.pumpAndSettle();
    expect(repository.removed, isTrue);
    expect(find.text('Arduino Uno'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('embedded create and edit preserve listings beneath a staged modal', (tester) async {
    tester.view.physicalSize = const Size(1100, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _Repository();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Row(children: [
      const SizedBox(width: 260),
      Expanded(child: MarketplaceScreen(repository: repository, embedded: true)),
    ]))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create listing'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.text('Step 1 of 3 · Component information'), findsOneWidget);
    final price = find.widgetWithText(TextFormField, 'Price per item');
    final quantity = find.widgetWithText(TextFormField, 'Available quantity');
    final description = find.widgetWithText(TextFormField, 'Description');
    expect(tester.getTopLeft(price).dy, closeTo(tester.getTopLeft(quantity).dy, 1));
    expect(tester.getTopLeft(description).dy, greaterThan(tester.getTopLeft(price).dy));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Use 5–120 characters'), findsOneWidget);
    expect(repository.calls, 0);
    await tester.tap(find.byTooltip('Close listing editor'));
    await tester.pumpAndSettle();
    if (find.text('Discard').evaluate().isNotEmpty) {
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
    }
    expect(find.byType(Dialog), findsNothing);
    expect(find.text('Arduino Uno'), findsOneWidget);

    await selectListingAction(tester, 'Arduino Uno', 'Edit');
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.text('Edit listing'), findsOneWidget);
    final title = find.widgetWithText(TextFormField, 'Arduino Uno');
    expect(title, findsOneWidget);
    await tester.enterText(title, 'Arduino Uno updated');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Step 2 of 3 · Photos & specifications'), findsOneWidget);
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, 'Arduino Uno updated'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Step 3 of 3 · Review listing'), findsOneWidget);
    expect(find.text('Arduino Uno updated'), findsOneWidget);
    expect(repository.editCalls, 0);
    await tester.tap(find.byTooltip('Close listing editor'));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('Step 3 of 3 · Review listing'), findsOneWidget);
    await tester.tap(find.byTooltip('Close listing editor'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save draft & close'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    await selectListingAction(tester, 'Arduino Uno', 'Edit');
    await tester.pumpAndSettle();
    expect(find.text('Step 3 of 3 · Review listing'), findsOneWidget);
    expect(find.text('Arduino Uno updated'), findsOneWidget);
    await tester.tap(find.byTooltip('Close listing editor'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(find.text('Your listings'), findsOneWidget);
    expect(repository.editCalls, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('listing status filters use real results', (tester) async {
    await tester.pumpWidget(MaterialApp(home: MarketplaceScreen(repository: _Repository())));
    await tester.pumpAndSettle();
    expect(find.text('Arduino Uno'), findsOneWidget);
    await tester.tap(find.text('Rejected  1'));
    await tester.pumpAndSettle();
    expect(find.text('Arduino Uno'), findsNothing);
    expect(find.text('Rejected motor'), findsOneWidget);
    expect(find.text('Review feedback available'), findsOneWidget);
    await openListingMenu(tester, 'Rejected motor');
    expect(find.text('Preview listing'), findsNothing);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    final details = find.descendant(of: listingCard('Rejected motor'), matching: find.text('Details'));
    await tester.ensureVisible(details);
    await tester.tap(details);
    await tester.pumpAndSettle();
    expect(find.text('Needs more detail'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Arduino Uno'), findsNothing);
    expect(find.text('Rejected motor'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('compact seller workspace shares four-column geometry and status summary filters', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _Repository();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: MarketplaceScreen(
      repository: repository, workspaceRightInset: 24, compactWorkspace: true,
      workspaceCategories: const {
        1: ('Boards', Icons.memory),
        2: ('Motors', Icons.settings),
      },
    ))));
    await tester.pumpAndSettle();
    final grid = tester.widget<GridView>(find.byType(GridView));
    expect((grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount).crossAxisCount, 4);
    final categories = find.byType(EngiBrowseSidebar);
    expect(tester.widget<EngiBrowseSidebar>(categories).quiet, isTrue);
    expect(find.descendant(of: categories, matching: find.text('Boards')), findsOneWidget);
    expect(find.descendant(of: categories, matching: find.text('Motors')), findsNothing);
    expect(find.byType(DropdownButton<String>), findsNothing);
    final all = find.byKey(const ValueKey('listing-status-all'));
    final rejected = find.byKey(const ValueKey('listing-status-rejected'));
    final sold = find.byKey(const ValueKey('listing-status-sold'));
    expect(find.descendant(of: all, matching: find.text('2')), findsOneWidget);
    expect(find.descendant(of: rejected, matching: find.text('1')), findsOneWidget);
    expect(find.descendant(of: sold, matching: find.text('0')), findsOneWidget);
    await tester.tap(rejected);
    await tester.pumpAndSettle();
    expect(listingCard('Arduino Uno'), findsNothing);
    expect(listingCard('Rejected motor'), findsOneWidget);
    await tester.tap(all);
    await tester.pumpAndSettle();
    expect(listingCard('Arduino Uno'), findsOneWidget);
    expect(listingCard('Rejected motor'), findsOneWidget);
    expect(find.byTooltip('Listing actions'), findsNothing);
    await tester.tap(find.byTooltip('Refresh listings'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

}
