import '../services/auth_session.dart';
import '../models/profile_identity.dart';

/// Home uses the same approved listing IDs as Marketplace details.
Future<List<Map<String, dynamic>>> loadHomeProducts(AuthApi api) async {
  final responses = await Future.wait([
    api.request('GET', '/catalog/components'),
    api.request('GET', '/catalog/categories'),
    api.request('GET', '/marketplace/approved'),
  ]);
  final rows = responses[0]['items'];
  final categories = responses[1]['items'];
  final listings = responses[2]['items'];
  if (rows is! List || categories is! List || listings is! List) {
    throw const FormatException('Invalid marketplace response');
  }
  final names = <String, String>{
    for (final category in categories.whereType<Map>())
      '${category['id']}': '${category['name']}',
  };
  return [
    for (final row in rows.whereType<Map>())
      <String, dynamic>{
        ...Map<String, dynamic>.from(row),
        'categoryName': names['${row['categoryId']}'] ?? 'Other',
        'resolvedImageUrl': api.resolveCatalogImage(row['imageUrl']),
      },
    for (final listing in listings.whereType<Map>())
      <String, dynamic>{
        'id': 'listing:${listing['id']}',
        'name': listing['title'],
        'categoryName': names['${listing['categoryId']}'] ?? 'Student listing',
        'supplierName': (listing['seller'] as Map?)?['name'] ?? 'Student seller',
        'sellerId': (listing['seller'] as Map?)?['id'],
        'sellerAvatarUrl': ProfileIdentity.mediaUrl((listing['seller'] as Map?)?['avatarUrl']),
        'description': listing['description'],
        'quantityAvailable': listing['quantityAvailable'],
        'isStudentListing': true,
        'itemCondition': listing['itemCondition'],
        'priceNis': listing['priceIls'],
        'createdAt': listing['createdAt'],
        'resolvedImageUrl': (listing['imageUrls'] is List
          ? listing['imageUrls'] as List : const [])
          .map(api.resolveListingImage).whereType<String>().firstOrNull,
        'resolvedImageUrls': (listing['imageUrls'] is List
          ? listing['imageUrls'] as List : const [])
          .map(api.resolveListingImage).whereType<String>().toList(),
      },
  ];
}
