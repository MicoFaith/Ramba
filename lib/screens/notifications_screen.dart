import 'package:material_ui/material_ui.dart';

import '../navigation/ramba_route.dart';
import '../services/api_client.dart';
import '../services/order_service.dart';
import '../state/notifications.dart';
import '../theme/ramba_theme.dart';
import '../widgets/product_grid.dart' show FadeUp;
import '../widgets/shop_page.dart';
import '../widgets/tab_header.dart';
import 'order_detail_screen.dart';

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
  String? _openingId;

  @override
  void initState() {
    super.initState();
    notifications.load();
  }

  Future<void> _openOrder(AppNotification notification) async {
    final orderId = notification.orderId.trim();
    if (orderId.isEmpty || _openingId != null) return;
    setState(() => _openingId = notification.id);
    try {
      final order = await orderService.fetchOrder(orderId);
      if (!mounted) return;
      await Navigator.of(context).push(
        rambaRoute<void>(OrderDetailScreen(order: order)),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Could not open that order right now.')),
        );
    } finally {
      if (mounted) setState(() => _openingId = null);
    }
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
              message:
                  'When an order moves, for example when it ships, you will see it here.',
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
                opening: _openingId == items[index].id,
                onTap: () => _openOrder(items[index]),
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
    required this.opening,
    required this.onTap,
  });

  final AppNotification notification;
  final bool showDot;
  final double scale;
  final bool opening;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final canOpen = notification.orderId.trim().isNotEmpty;
    return Semantics(
      container: true,
      button: canOpen,
      label:
          '${showDot ? 'New. ' : ''}${notification.title}. ${notification.body}. ${notification.when}',
      excludeSemantics: true,
      onTap: canOpen ? onTap : null,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: canOpen ? onTap : null,
          borderRadius: BorderRadius.circular(18 * s),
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
                  child: opening
                      ? Padding(
                          padding: EdgeInsets.all(10 * s),
                          child: const CircularProgressIndicator(
                            strokeWidth: 2,
                            color: RambaColors.brandGreen,
                          ),
                        )
                      : Icon(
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
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              notification.when,
                              style: rambaText(
                                size: 11 * s,
                                color: RambaColors.mutedText,
                                weight: 400,
                              ),
                            ),
                          ),
                          if (canOpen)
                            Text(
                              'View order',
                              style: rambaText(
                                size: 11 * s,
                                color: RambaColors.greenText,
                                weight: 600,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
