import 'package:flutter/foundation.dart';

/// The items the person looked at lately, newest first, for the "Recently
/// viewed" row on the home screen.
class RecentlyViewed extends ChangeNotifier {
  final List<String> _ids = [];

  List<String> get ids => List.unmodifiable(_ids);

  void add(String id) {
    if (_ids.isNotEmpty && _ids.first == id) return;
    _ids.remove(id);
    _ids.insert(0, id);
    if (_ids.length > 10) _ids.removeLast();
    notifyListeners();
  }

  void clear() {
    if (_ids.isEmpty) return;
    _ids.clear();
    notifyListeners();
  }
}

final RecentlyViewed recentlyViewed = RecentlyViewed();