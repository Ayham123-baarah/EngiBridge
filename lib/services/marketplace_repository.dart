import 'sound_service.dart';
import '../models/marketplace_listing.dart';
import '../models/listing_photo.dart';
import '../models/listing_category.dart';
import 'auth_session.dart';

/// NestJS Marketplace repository. Seller identity is taken ONLY from the JWT
/// on the server. The client never transmits a seller ID or review status.
class MarketplaceRepository {
  const MarketplaceRepository();

  Future<Map<String, dynamic>> createOrder({
    required String requestId,
    required String listingId,
    required int quantity,
    required String expectedUnitPriceIls,
  }) async {
    return authSession.authorizedRequest('POST', '/marketplace/orders', body: {
      'requestId': requestId,
      'listingId': listingId,
      'quantity': quantity,
      'expectedUnitPriceIls': expectedUnitPriceIls,
    });
  }

  Future<List<Map<String, dynamic>>> getOrders({bool sales = false}) async {
    final response = await authSession.authorizedRequest(
      'GET', sales ? '/marketplace/orders/sales' : '/marketplace/orders/mine',
    );
    final rows = response['items'];
    if (rows is! List) throw const FormatException('Invalid orders response');
    return rows.map((row) => Map<String, dynamic>.from(row as Map)).toList();
  }

  Future<void> updateOrder(String id, String action) async {
    await authSession.authorizedRequest('PATCH', '/marketplace/orders/$id',
      body: {'action': action});
  }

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
      'description': data['description'], 'item_condition': data['itemCondition'],
      'availability': (data['availability'] ?? 'AVAILABLE').toString().toLowerCase(),
      'revision': data['revision'], 'created_at': data['createdAt'],
      'image_urls': data['imageUrls'],
      'specifications': data['specifications'],
      'category_id': data['categoryId'],
      'subcategory_id': data['subcategoryId'],
      });
    }).toList();
  }

  Future<void> editListing({
    required MarketplaceListing listing,
    required String title, required String description, required String priceIls,
    required int quantityAvailable, required String itemCondition,
    required int categoryId, int? subcategoryId,
    required List<String> retainedImageUrls,
    List<ListingPhoto> photos = const [],
    List<String> specifications = const [],
    List<int>? photoOrder,
  }) async {
    final amount = num.tryParse(priceIls.trim());
    if (amount == null || !amount.isFinite || amount <= 0 || amount > 9999999999.99) {
      throw const FormatException('Invalid shekel price');
    }
    if (retainedImageUrls.length + photos.length < 1 || retainedImageUrls.length + photos.length > ListingPhoto.maxCount ||
        photos.any((p) => p.bytes.isEmpty || p.bytes.length > ListingPhoto.maxBytes) ||
        retainedImageUrls.any((p) => !listing.imageUrls.contains(p))) {
      throw const FormatException('Invalid listing photos');
    }
    final details = <String, dynamic>{
      'title': title.trim(), 'description': description.trim(), 'priceIls': amount,
      'quantityAvailable': quantityAvailable, 'itemCondition': itemCondition,
      'categoryId': categoryId, 'subcategoryId': subcategoryId,
      'specifications': specifications,
      'photoOrder': ?photoOrder,
      'revision': listing.revision,
      'retainImageFiles': retainedImageUrls.map((path) => Uri.parse(path).pathSegments.last).toList(),
    };
    final path = '/marketplace/${listing.id}';
    if (photos.isEmpty) {
      await authSession.authorizedRequest('PATCH', path, body: details);
    } else {
      await authSession.uploadEditedListing(listing.id, details, photos);
    }
  }

  Future<void> updateStock(MarketplaceListing listing, int quantity) async {
    await authSession.authorizedRequest('PATCH', '/marketplace/${listing.id}/stock',
      body: {'revision':listing.revision,'quantityAvailable':quantity});
  }

  Future<void> reportListing(String id,String reason,String detail) async {
    await authSession.authorizedRequest('POST','/community/listings/$id/report',
      body:{'reason':reason,'detail':detail});
  }

  Future<void> markSold(MarketplaceListing listing) async {
    await authSession.authorizedRequest('PATCH', '/marketplace/${listing.id}/sold',
      body: {'revision': listing.revision});
  }

  Future<void> archiveListing(MarketplaceListing listing) async {
    await authSession.authorizedRequest('PATCH', '/marketplace/${listing.id}/archive',
      body: {'revision': listing.revision});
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
    List<String> specifications = const [],
    List<int>? photoOrder,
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
        'specifications': specifications,
    };
    if (photos.isEmpty || photos.length > ListingPhoto.maxCount || photos.any((p) =>
        p.bytes.isEmpty || p.bytes.length > ListingPhoto.maxBytes)) {
      throw const FormatException('Choose 1 to 5 photos, at most 25 MiB each.');
    }
    final data = await soundService.feedback(() => authSession.uploadListing(details, photos),EngiSound.success);
    return MarketplaceListing.fromJson({
      'id': data['id'], 'title': data['title'],
      'price_ils': data['priceIls'],
      'quantity_available': data['quantityAvailable'],
      'status': (data['status'] ?? '').toString().toLowerCase(),
      'rejection_reason': data['rejectionReason'],
      'description': data['description'], 'item_condition': data['itemCondition'],
      'availability': (data['availability'] ?? 'AVAILABLE').toString().toLowerCase(),
      'revision': data['revision'], 'created_at': data['createdAt'],
      'image_urls': data['imageUrls'],
      'specifications': data['specifications'],
      'category_id': data['categoryId'],
      'subcategory_id': data['subcategoryId'],
    });
  }
}
