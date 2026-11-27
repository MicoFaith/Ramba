import 'package:flutter/services.dart';

/// Finds the product videos bundled with the app.
///
/// Put an MP4 in `assets/videos/` named after the product id (for example
/// `lamu-armchair.mp4`) and that product gets a playing video automatically.
class VideoLibrary {
  VideoLibrary._();

  static Set<String> _assets = {};

  /// Reads the list of bundled files. Call once before the app starts.
  static Future<void> load() async {
    try {
      final all = await AssetManifest.loadFromAssetBundle(rootBundle);
      _assets = all
          .listAssets()
          .where((path) => path.startsWith('assets/videos/') && path.endsWith('.mp4'))
          .toSet();
    } catch (_) {
      _assets = {};
    }
  }

  /// The video asset for a product, or null when there is none yet.
  static String? pathFor(String productId) {
    final path = 'assets/videos/$productId.mp4';
    return _assets.contains(path) ? path : null;
  }
}
