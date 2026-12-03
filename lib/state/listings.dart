import 'package:flutter/foundation.dart';

import '../data/products.dart';
import '../services/market_service.dart';

/// The items on the marketplace. Starts with Ramba's own items so the app is
/// never empty, then switches to the server's list (which includes what other
/// people are selling, renting and giving away).
class ListingsRepository extends ChangeNotifier {
  List<Product> _items = seedCatalog;
  bool _loading = false;
  bool _loaded = false;
  bool _offline = false;

  List<Product> get items => _items;
  bool get loading => _loading;

  /// True once the server's list has arrived at least once.
  bool get loaded => _loaded;

  /// True when the last refresh failed and the home is showing seed stock.
  bool get offline => _offline;

  Future<void> refresh() async {
    if (_loading) return;
    _loading = true;
    notifyListeners();
    try {
      final fetched = await marketService.fetchListings();
      final seeds = {for (final p in seedCatalog) p.id: p};
      _items = [
        for (final p in fetched) seeds[p.id] == null ? p : p.withSeed(seeds[p.id]!),
      ];
      _loaded = true;
      _offline = false;
    } on Object {
      // Offline or the server is down: keep what is on screen.
      _offline = true;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Back to the built-in items, for example when someone logs out.
  void reset() {
    _items = seedCatalog;
    _loaded = false;
    _offline = false;
    notifyListeners();
  }
}

final ListingsRepository listings = ListingsRepository();
