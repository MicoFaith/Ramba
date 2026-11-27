import 'package:material_ui/material_ui.dart';

/// One message in the notifications list.
class AppNotification {
  AppNotification({
    required this.title,
    required this.body,
    required this.when,
    required this.icon,
    this.unread = true,
  });

  final String title;
  final String body;
  final String when;
  final IconData icon;
  bool unread;
}

/// The notifications for the signed-in person. Sample messages for now.
class NotificationsController extends ChangeNotifier {
  final List<AppNotification> items = [
    AppNotification(
      title: 'Welcome to Ramba',
      body: 'Find furniture and equipment to reuse. Tap any card to see more.',
      when: 'Just now',
      icon: Icons.waving_hand_outlined,
    ),
    AppNotification(
      title: 'New in Storage',
      body: 'Ruhondo Bookshelf and Kivu Sideboard were just added.',
      when: '2 h ago',
      icon: Icons.fiber_new_rounded,
    ),
    AppNotification(
      title: 'Save what you like',
      body: 'Tap the heart on a product to find it again in Favorites.',
      when: 'Yesterday',
      icon: Icons.favorite_border_rounded,
    ),
  ];

  int get unreadCount => items.where((n) => n.unread).length;

  void markAllRead() {
    if (unreadCount == 0) return;
    for (final n in items) {
      n.unread = false;
    }
    notifyListeners();
  }

  void add(AppNotification notification) {
    items.insert(0, notification);
    notifyListeners();
  }

  void reset() {
    // Back to the starting messages after logging out.
    items.removeWhere((n) => n.icon == Icons.receipt_long_outlined);
    for (final n in items) {
      n.unread = true;
    }
    notifyListeners();
  }
}

final NotificationsController notifications = NotificationsController();
