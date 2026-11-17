import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/marketplace_listing.dart';

/// User-facing Marketplace writes. Security is enforced by PostgreSQL RLS.
class MarketplaceRepository {
  const MarketplaceRepository(this._client);

  final SupabaseClient _client;

  String _currentUserId() {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw StateError('Sign in to use the Marketplace');
    return id;
  }

  /// Read the signed-in person's submissions, including pending ones.
  Future<List<MarketplaceListing>> getMyListings() async {
    final userId = _currentUserId();
    final rows = await _client
        .from('marketplace_listings')
        .select('id,title,price_ils,quantity_available,status')
        .eq('seller_id', userId)
        .order('created_at', ascending: false);
    return rows.map(MarketplaceListing.fromJson).toList();
  }

  /// Never submit 'status': PostgreSQL defaults it to pending, and the
  /// authenticated role has no INSERT privilege on the status column.
  Future<MarketplaceListing> createListing({
    required String title,
    required String description,
    required String priceIls,
    required int quantityAvailable,
    required String itemCondition,
  }) async {
    final userId = _currentUserId();
    final cleanTitle = title.trim();
    final cleanDescription = description.trim();
    final amount = num.tryParse(priceIls.trim());

    if (cleanTitle.runes.length < 5 || cleanTitle.runes.length > 120) {
      throw const FormatException('Title must have 5–120 characters');
    }
    if (cleanDescription.runes.length < 10 ||
        cleanDescription.runes.length > 5000) {
      throw const FormatException('Description must have 10–5000 characters');
    }
    if (amount == null ||
        !amount.isFinite ||
        amount <= 0 ||
        amount > 9999999999.99 ||
        !RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(priceIls.trim())) {
      throw const FormatException(
        'Enter a positive price in ILS (up to 2 decimals)',
      );
    }
    if (quantityAvailable < 1 || quantityAvailable > 10000) {
      throw const FormatException('Quantity must be between 1 and 10000');
    }
    if (itemCondition != 'new' && itemCondition != 'used') {
      throw const FormatException('Choose new or used');
    }

    final row = await _client
        .from('marketplace_listings')
        .insert({
          'seller_id': userId,
          'title': cleanTitle,
          'description': cleanDescription,
          'price_ils': amount,
          'quantity_available': quantityAvailable,
          'item_condition': itemCondition,
        })
        .select('id,title,price_ils,quantity_available,status')
        .single();
    return MarketplaceListing.fromJson(row);
  }
}
