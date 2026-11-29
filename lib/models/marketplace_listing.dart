/// A seller-submitted Marketplace listing, always priced in shekels (ILS).
class MarketplaceListing {
  const MarketplaceListing({
    required this.id,
    required this.title,
    required this.priceIls,
    required this.quantityAvailable,
    required this.status,
    this.rejectionReason,
    this.description = '',
    this.itemCondition = 'used',
    this.availability = 'available',
    this.revision = 0,
    this.createdAt,
    this.imageUrls = const [],
    this.specifications = const [],
    this.categoryId,
    this.subcategoryId,
  });

  final String id;
  final String title;
  final num priceIls;
  final int quantityAvailable;
  final String status;
  final String? rejectionReason;
  final String description;
  final String itemCondition;
  final String availability;
  final int revision;
  final DateTime? createdAt;

  String get displayStatus => availability == 'sold' ? 'sold' : status;
  final List<String> imageUrls;
  final List<String> specifications;
  final int? categoryId;
  final int? subcategoryId;

  factory MarketplaceListing.fromJson(Map<String, dynamic> json) {
    final price = json['price_ils'];
    final quantity = json['quantity_available'];
    if (json['id'] is! String ||
        json['title'] is! String ||
        json['status'] is! String ||
        quantity is! int ||
        (price is! num && price is! String)) {
      throw const FormatException('Invalid Marketplace listing received');
    }
    final parsedPrice = price is num ? price : num.tryParse(price as String);
    if (parsedPrice == null) {
      throw const FormatException('Invalid Marketplace price');
    }
    return MarketplaceListing(
      id: json['id'] as String,
      title: json['title'] as String,
      priceIls: parsedPrice,
      quantityAvailable: quantity,
      status: json['status'] as String,
      rejectionReason: json['rejection_reason'] as String?,
      description: json['description'] as String? ?? '',
      itemCondition: json['item_condition'] as String? ?? 'used',
      availability: json['availability'] as String? ?? 'available',
      revision: json['revision'] as int? ?? 0,
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? ''),
      specifications: List<String>.unmodifiable((json['specifications'] as List? ?? const []).whereType<String>()),
      categoryId: json['category_id'] as int?,
      subcategoryId: json['subcategory_id'] as int?,
      imageUrls: List<String>.unmodifiable((json['image_urls'] is List
        ? json['image_urls'] as List : const []).whereType<String>()),
    );
  }
}
