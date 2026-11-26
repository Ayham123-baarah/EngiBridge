import '../models/marketplace_listing.dart';
import 'auth_session.dart';

/// NestJS Marketplace repository. Seller identity is taken ONLY from the JWT
/// on the server. The client never transmits a seller ID or review status.
class MarketplaceRepository {
  const MarketplaceRepository();

  Future<List<MarketplaceListing>> getMyListings() async {
    final response = await authSession.authorizedRequest('GET', '/marketplace/mine');
    final rows = response['items'];
    if (rows is! List) throw const FormatException('Invalid listings response');
    return rows.map((row) {
      final data = Map<String, dynamic>.from(row as Map);
      return MarketplaceListing.fromJson({
        'id': data['id'], 'title': data['title'],
        'price_ils': data['priceIls'],
        'quantity_available': data['quantityAvailable'],
        'status': (data['status'] ?? '').toString().toLowerCase(),
        'rejection_reason': data['rejectionReason'],
      });
    }).toList();
  }

  Future<MarketplaceListing> createListing({
    required String title,
    required String description,
    required String priceIls,
    required int quantityAvailable,
    required String itemCondition,
  }) async {
    final amount = num.tryParse(priceIls.trim());
    if (amount == null || amount <= 0 || amount > 9999999999.99) {
      throw const FormatException('Invalid shekel price');
    }
    final data = await authSession.authorizedRequest(
      'POST', '/marketplace',
      body: {
        'title': title.trim(),
        'description': description.trim(),
        'priceIls': amount,
        'quantityAvailable': quantityAvailable,
        'itemCondition': itemCondition,
      },
    );
    return MarketplaceListing.fromJson({
      'id': data['id'], 'title': data['title'],
      'price_ils': data['priceIls'],
      'quantity_available': data['quantityAvailable'],
      'status': (data['status'] ?? '').toString().toLowerCase(),
      'rejection_reason': data['rejectionReason'],
    });
  }
}
