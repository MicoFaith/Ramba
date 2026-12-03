import 'package:material_ui/material_ui.dart';

import '../services/market_service.dart';
import 'session.dart';

/// One message in the notifications list.
class AppNotification {
  AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.at,
    required this.icon,
    this.orderId = '',
    this.unread = true,
  });

  final String id;
  final String title;
  final String body;
  final DateTime at;
  final IconData icon;
  final String orderId;
  bool unread;

  /// "Just now", "3 h ago", "Yesterday"...
  String get when {
    final gap = DateTime.now().difference(at);
    if (gap.inMinutes < 2) return 'Just now';
    if (gap.inHours < 1) return '${gap.inMinutes} min ago';
    if (gap.inDays < 1) return '${gap.inHours} h ago';
    if (gap.inDays == 1) return 'Yesterday';
    if (gap.inDays < 7) return '${gap.inDays} days ago';
    return '${at.day}/${at.month}/${at.year}';
  }
}

/// Order updates for the signed-in person. They come from the server, so what
/// you see here is what really happened to your orders and sales.
class NotificationsController extends ChangeNotifier {
  List<AppNotification> items = [];
  final Set<String> _seen = {};
  bool _loading = false;

  int get unreadCount => items.where((n) => n.unread).length;

  /// Asks the server for the latest updates. Quietly does nothing when signed
  /// out or offline.
  Future<void> load() async {
    if (!session.signedIn || _loading) return;
    _loading = true;
    try {
      final fetched = await marketService.fetchNotifications();
      items = [
        for (final n in fetched)
          AppNotification(
            id: n.id,
            title: n.title,
            body: n.body,
            at: n.at,
            orderId: n.orderId,
            icon: n.seller
                ? Icons.storefront_outlined
                : Icons.local_shipping_outlined,
            unread: !_seen.contains(n.id),
          ),
      ];
      notifyListeners();
    } on Object {
      // Offline: keep what is shown.
    } finally {
      _loading = false;
    }
  }

  void markAllRead() {
    if (unreadCount == 0) return;
    for (final n in items) {
      n.unread = false;
      _seen.add(n.id);
    }
    notifyListeners();
  }

  /// Clears everything, for example after logging out.
  void reset() {
    items = [];
    _seen.clear();
    notifyListeners();
  }
}

final NotificationsController notifications = NotificationsController();
