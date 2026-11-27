import 'package:flutter/foundation.dart';

import '../data/products.dart';

/// The products a person has marked with a heart. Kept in memory for now.
class FavoritesController extends ChangeNotifier {
  final Set<String> _ids = {};

  bool contains(String productId) => _ids.contains(productId);

  void toggle(String productId) {
    if (!_ids.remove(productId)) _ids.add(productId);
    notifyListeners();
  }

  /// Forgets every favourite, for example when someone logs out.
  void clear() {
    if (_ids.isEmpty) return;
    _ids.clear();
    notifyListeners();
  }

  /// Favourite products, in catalogue order.
  List<Product> get products =>
      catalog.where((product) => _ids.contains(product.id)).toList();
}

/// Shared by every screen so a heart looks the same everywhere.
final FavoritesController favorites = FavoritesController();
