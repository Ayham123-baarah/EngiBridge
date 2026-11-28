class ListingCategory {
  const ListingCategory(this.id, this.name, this.subcategories);
  final int id;
  final String name;
  final List<ListingSubcategory> subcategories;
}

class ListingSubcategory {
  const ListingSubcategory(this.id, this.name);
  final int id;
  final String name;
}

/// Build choices only from catalog records supplied by the server.
List<ListingCategory> listingCategories(List<dynamic> categories, List<dynamic> subs) {
  return [
    for (final cat in categories.whereType<Map>())
      if (cat['id'] is int && cat['name'] is String)
        ListingCategory(cat['id'] as int, cat['name'] as String, [
          for (final sub in subs.whereType<Map>())
            if (sub['categoryId'] == cat['id'] && sub['id'] is int && sub['name'] is String)
              ListingSubcategory(sub['id'] as int, sub['name'] as String),
        ]),
  ];
}
