import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/screens/marketplace_screen.dart';
import 'package:engibridge/models/marketplace_listing.dart';
import 'package:engibridge/models/listing_photo.dart';
import 'package:engibridge/services/marketplace_repository.dart';

class _Repository extends MarketplaceRepository {
  int calls = 0;
  MarketplaceListing? submitted;
  String? submittedDescription;
  String? submittedCondition;
  @override
  Future<List<MarketplaceListing>> getMyListings() async => const [
    MarketplaceListing(id: 'a', title: 'Arduino Uno', priceIls: 40,
      quantityAvailable: 2, status: 'pending'),
    MarketplaceListing(id: 'b', title: 'Rejected motor', priceIls: 20,
      quantityAvailable: 1, status: 'rejected', rejectionReason: 'Needs more detail'),
  ];

  @override
  Future<MarketplaceListing> createListing({
    required String title, required String description, required String priceIls,
    required int quantityAvailable, required String itemCondition,
    List<ListingPhoto> photos = const [],
  }) async {
    calls++;
    submittedDescription = description;
    submittedCondition = itemCondition;
    return submitted = MarketplaceListing(id: 'new', title: title,
      priceIls: num.parse(priceIls), quantityAvailable: quantityAvailable,
      status: 'pending');
  }
}

void main() {
  for (final width in [320.0, 1100.0]) {
    testWidgets('selling form fits $width and validates before submit', (tester) async {
      tester.view.physicalSize = Size(width, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repository = _Repository();
      await tester.pumpWidget(MaterialApp(home: MarketplaceScreen(
        openCreate: true, repository: repository)));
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
      expect(repository.calls, 1);
      expect(repository.submitted?.title, 'Arduino Uno R3');
      expect(repository.submitted?.priceIls, 45);
      expect(repository.submitted?.quantityAvailable, 1);
      expect(repository.submittedDescription, 'A working development board.');
      expect(repository.submittedCondition, 'used');
      expect(find.text('Your listings'), findsOneWidget);
      expect(find.text('Pending review'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'Listings layout after submission');
    });
  }

  testWidgets('listing status filters use real results', (tester) async {
    await tester.pumpWidget(MaterialApp(home: MarketplaceScreen(repository: _Repository())));
    await tester.pumpAndSettle();
    expect(find.text('Arduino Uno'), findsOneWidget);
    await tester.tap(find.text('Rejected  1'));
    await tester.pumpAndSettle();
    expect(find.text('Arduino Uno'), findsNothing);
    expect(find.text('Needs more detail'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
