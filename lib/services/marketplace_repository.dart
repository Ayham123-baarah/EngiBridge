import '../models/marketplace_listing.dart';
import '../models/listing_photo.dart';
import '../models/listing_category.dart';
import 'auth_session.dart';

/// NestJS Marketplace repository. Seller identity is taken ONLY from the JWT
/// on the server. The client never transmits a seller ID or review status.
class MarketplaceRepository {
  const MarketplaceRepository();

  Future<List<ListingCategory>> getCategories() async {
    final api = AuthApi();
    try {
      final responses = await Future.wait([
        api.request('GET', '/catalog/categories'),
        api.request('GET', '/catalog/subcategories'),
      ]);
      final categories = responses[0]['items'];
      final subs = responses[1]['items'];
      if (categories is! List || subs is! List) {
        throw const FormatException('Invalid category response');
      }
      return listingCategories(categories, subs);
    } finally {
      api.close();
    }
  }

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
      'image_urls': data['imageUrls'],
      'category_id': data['categoryId'],
      'subcategory_id': data['subcategoryId'],
      });
    }).toList();
  }

  Future<MarketplaceListing> createListing({
    required String title,
    required String description,
    required String priceIls,
    required int quantityAvailable,
    required String itemCondition,
    required int categoryId,
    int? subcategoryId,
    List<ListingPhoto> photos = const [],
  }) async {
    final amount = num.tryParse(priceIls.trim());
    if (amount == null || amount <= 0 || amount > 9999999999.99) {
      throw const FormatException('Invalid shekel price');
    }
    final details = <String, dynamic>{
        'title': title.trim(),
        'description': description.trim(),
        'priceIls': amount,
        'quantityAvailable': quantityAvailable,
        'itemCondition': itemCondition,
        'categoryId': categoryId,
        'subcategoryId': subcategoryId,
    };
    if (photos.length > ListingPhoto.maxCount || photos.any((p) =>
        p.bytes.isEmpty || p.bytes.length > ListingPhoto.maxBytes)) {
      throw const FormatException('Choose up to 5 photos, at most 5 MiB each.');
    }
    final data = photos.isEmpty
      ? await authSession.authorizedRequest('POST', '/marketplace', body: details)
      : await authSession.uploadListing(details, photos);
    return MarketplaceListing.fromJson({
      'id': data['id'], 'title': data['title'],
      'price_ils': data['priceIls'],
      'quantity_available': data['quantityAvailable'],
      'status': (data['status'] ?? '').toString().toLowerCase(),
      'rejection_reason': data['rejectionReason'],
      'image_urls': data['imageUrls'],
      'category_id': data['categoryId'],
      'subcategory_id': data['subcategoryId'],
    });
  }
}
