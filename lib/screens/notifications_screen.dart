import 'package:material_ui/material_ui.dart';

import '../state/notifications.dart';
import '../theme/ramba_theme.dart';
import '../widgets/product_grid.dart' show FadeUp;
import '../widgets/shop_page.dart';
import '../widgets/tab_header.dart';

/// Order updates for what you bought, rented, sold or claimed.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  // Which messages were unread when the page opened. They keep their dot while
  // the person reads them, even though everything counts as read right away.
  final Set<String> _dots = {};

  @override
  void initState() {
    super.initState();
    notifications.load();
  }

  @override
  Widget build(BuildContext context) {
    return ShopPage(
      title: 'Notifications',
      builder: (context, s, width) => ListenableBuilder(
        listenable: notifications,
        builder: (context, _) {
          final items = notifications.items;
          for (final n in items) {
            if (n.unread) _dots.add(n.id);
          }
          if (notifications.unreadCount > 0) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              notifications.markAllRead();
            });
          }
          if (items.isEmpty) {
            return EmptyState(
              scale: s,
              icon: Icons.notifications_none_rounded,
              title: 'Nothing new',
              message: 'When an order moves, for example when it ships, you will see it here.',
            );
          }
          return ListView.separated(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(14 * s, 8 * s, 14 * s, 24 * s),
            itemCount: items.length,
            separatorBuilder: (context, _) => SizedBox(height: 10 * s),
            itemBuilder: (context, index) => FadeUp(
              delay: Duration(milliseconds: 50 * index),
              child: _NotificationTile(
                notification: items[index],
                showDot: _dots.contains(items[index].id),
                scale: s,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.notification,
    required this.showDot,
    required this.scale,
  });

  final AppNotification notification;
  final bool showDot;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Semantics(
      container: true,
      label:
          '${showDot ? 'New. ' : ''}${notification.title}. ${notification.body}. ${notification.when}',
      excludeSemantics: true,
      child: GlassCard(
        padding: EdgeInsets.all(14 * s),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42 * s,
              height: 42 * s,
              decoration: BoxDecoration(
                color: RambaColors.greenTint,
                borderRadius: BorderRadius.circular(14 * s),
              ),
              child: Icon(
                notification.icon,
                size: 22 * s,
                color: RambaColors.greenText,
              ),
            ),
            SizedBox(width: 12 * s),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          notification.title,
                          style: rambaText(
                            size: 14 * s,
                            color: RambaColors.strongText,
                            weight: 600,
                          ),
                        ),
                      ),
                      if (showDot)
                        Container(
                          width: 9,
                          height: 9,
                          margin: const EdgeInsets.only(left: 8),
                          decoration: const BoxDecoration(
                            color: RambaColors.brandGreen,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: 3 * s),
                  Text(
                    notification.body,
                    style: rambaText(
                      size: 12.6 * s,
                      color: const Color(0xFF444444),
                      weight: 400,
                      height: 1.4,
                    ),
                  ),
                  SizedBox(height: 6 * s),
                  Text(
                    notification.when,
                    style: rambaText(
                      size: 11 * s,
                      color: RambaColors.mutedText,
                      weight: 400,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
