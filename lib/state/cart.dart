import 'package:flutter/foundation.dart';

import '../data/products.dart';

/// One line in the cart: a product and how many of it.
class CartLine {
  const CartLine(this.product, this.quantity);

  final Product product;
  final int quantity;

  int get total => product.priceFrw * quantity;
}

/// What the person has added to buy. Kept in memory for now.
class CartController extends ChangeNotifier {
  static const int maxPerItem = 9;

  final Map<String, int> _quantities = {};

  /// Cart lines in the order the products were added.
  List<CartLine> get lines => [
        for (final entry in _quantities.entries)
          if (productById(entry.key) case final product?)
            CartLine(product, entry.value),
      ];

  bool get isEmpty => _quantities.isEmpty;

  /// Total number of items, counting quantities.
  int get itemCount => _quantities.values.fold(0, (sum, q) => sum + q);

  int get subtotal => lines.fold(0, (sum, line) => sum + line.total);

  int quantityOf(String productId) => _quantities[productId] ?? 0;

  void add(Product product, {int quantity = 1}) {
    final next = (quantityOf(product.id) + quantity).clamp(1, maxPerItem);
    _quantities[product.id] = next;
    notifyListeners();
  }

  /// Sets an exact quantity. Zero removes the product.
  void setQuantity(Product product, int quantity) {
    if (quantity <= 0) {
      _quantities.remove(product.id);
    } else {
      _quantities[product.id] = quantity.clamp(1, maxPerItem);
    }
    notifyListeners();
  }

  void remove(Product product) {
    if (_quantities.remove(product.id) != null) notifyListeners();
  }

  void clear() {
    if (_quantities.isEmpty) return;
    _quantities.clear();
    notifyListeners();
  }
}

final CartController cart = CartController();
