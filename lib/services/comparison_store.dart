import 'package:flutter/foundation.dart';
import 'auth_session.dart';
import 'home_products.dart';

class ComparisonSelection {
  const ComparisonSelection({required this.key, required this.name, this.imageUrl});
  final String key;
  final String name;
  final String? imageUrl;
}

class ComparisonStore extends ChangeNotifier {
  static const limit = 4;
  final Map<String, ComparisonSelection> _selected = {};
  List<ComparisonSelection> get items => List.unmodifiable(_selected.values);
  bool contains(String key) => _selected.containsKey(key);

  bool toggle(ComparisonSelection item) {
    if (contains(item.key)) {
      remove(item.key);
      return true;
    }
    if (_selected.length >= limit) return false;
    _selected[item.key] = item;
    notifyListeners();
    return true;
  }

  void remove(String key) {
    if (_selected.remove(key) != null) notifyListeners();
  }

  void clear() {
    if (_selected.isEmpty) return;
    _selected.clear();
    notifyListeners();
  }
}

String comparisonProductKey(Map<String, dynamic> product) =>
    product['isStudentListing'] == true ? '${product['id']}' : 'catalog:${product['id']}';

Future<Map<String, Map<String, dynamic>>> loadComparisonProducts() async {
  final api = AuthApi();
  try {
    final products = await loadHomeProducts(api);
    return {for (final product in products) comparisonProductKey(product): product};
  } finally {
    api.close();
  }
}
