import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/models/marketplace_listing.dart';

void main() {
  group('MarketplaceListing.fromJson', () {
    test('parses a pending listing with a numeric shekel price', () {
      final listing = MarketplaceListing.fromJson({
        'id': 'listing-1',
        'title': 'Arduino Uno R3',
        'price_ils': 75.50,
        'quantity_available': 3,
        'status': 'pending',
      });
      expect(listing.id, 'listing-1');
      expect(listing.priceIls, 75.5);
      expect(listing.quantityAvailable, 3);
      expect(listing.status, 'pending');
    });

    test('accepts numeric string returned by Postgres numeric', () {
      final listing = MarketplaceListing.fromJson({
        'id': 'listing-1',
        'title': 'NEMA 23 Motor',
        'price_ils': '200.00',
        'quantity_available': 1,
        'status': 'pending',
      });
      expect(listing.priceIls, 200);
    });

    test('includes seller-facing reason for rejected listing', () {
      final listing = MarketplaceListing.fromJson({
        'id': 'listing-2',
        'title': 'Used Motor',
        'price_ils': 40,
        'quantity_available': 1,
        'status': 'rejected',
        'rejection_reason': 'Insufficient item details',
      });
      expect(listing.rejectionReason, 'Insufficient item details');
    });

    test('allows no rejection reason on pending listing', () {
      final listing = MarketplaceListing.fromJson({
        'id': 'listing-3',
        'title': 'Arduino Uno R3',
        'price_ils': 75,
        'quantity_available': 2,
        'status': 'pending',
      });
      expect(listing.rejectionReason, isNull);
    });

    test('rejects missing quantity', () {
      expect(
        () => MarketplaceListing.fromJson({
          'id': 'listing-1',
          'title': 'NEMA 23 Motor',
          'price_ils': 200,
          'status': 'pending',
        }),
        throwsFormatException,
      );
    });

    test('rejects an invalid price', () {
      expect(
        () => MarketplaceListing.fromJson({
          'id': 'listing-1',
          'title': 'NEMA 23 Motor',
          'price_ils': 'not a price',
          'quantity_available': 1,
          'status': 'pending',
        }),
        throwsFormatException,
      );
    });
  });
}
