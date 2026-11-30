import 'package:material_ui/material_ui.dart';

import '../data/products.dart';
import '../navigation/ramba_route.dart';
import '../services/api_client.dart';
import '../services/order_service.dart';
import '../state/app_nav.dart';
import '../theme/ramba_theme.dart';
import '../utils/format.dart';
import '../widgets/product_widgets.dart' show ProductImage;
import '../widgets/ramba_button.dart';
import '../widgets/shop_page.dart';
import 'order_detail_screen.dart';

/// How an order is shown: a short label, a colour and an icon.
class OrderStatusStyle {
  const OrderStatusStyle(this.label, this.color, this.background, this.icon);

  final String label;
  final Color color;
  final Color background;
  final IconData icon;

  static const _green = Color(0xFF1F652D);
  static const _greenBg = Color(0xFFDCEBDD);
  static const _amber = Color(0xFF8A5A00);
  static const _amberBg = Color(0xFFFBEBC8);
  static const _red = Color(0xFFB02A1D);
  static const _redBg = Color(0xFFF8DAD6);
  static const _grey = Color(0xFF5A5A5A);
  static const _greyBg = Color(0xFFE8E8E8);

  /// The headline for a whole order: the payment first, then the delivery
  /// that is furthest from done.
  factory OrderStatusStyle.ofOrder(OrderResult order) {
    switch (order.state) {
      case OrderState.pendingPayment:
        return const OrderStatusStyle(
          'Waiting for payment',
          _amber,
          _amberBg,
          Icons.hourglass_bottom_rounded,
        );
      case OrderState.paymentFailed:
        return const OrderStatusStyle(
          'Payment failed',
          _red,
          _redBg,
          Icons.error_outline_rounded,
        );
      case OrderState.cancelled:
        return const OrderStatusStyle(
          'Cancelled',
          _grey,
          _greyBg,
          Icons.cancel_outlined,
        );
      case OrderState.paid:
      case OrderState.confirmed:
        final active = [
          for (final s in order.shipments)
            if (s.state != ShipmentState.cancelled) s.state,
        ]..sort((a, b) => a.index.compareTo(b.index));
        if (active.isEmpty) {
          return OrderStatusStyle(
            order.isDonation ? 'Claimed' : 'Paid',
            _green,
            _greenBg,
            Icons.check_circle_outline_rounded,
          );
        }
        return OrderStatusStyle.ofShipment(active.first);
    }
  }

  /// One delivery.
  factory OrderStatusStyle.ofShipment(ShipmentState state) => switch (state) {
        ShipmentState.awaitingPayment => const OrderStatusStyle(
            'Waiting for payment',
            _amber,
            _amberBg,
            Icons.hourglass_bottom_rounded,
          ),
        ShipmentState.awaitingSeller => const OrderStatusStyle(
            'Waiting for seller',
            _amber,
            _amberBg,
            Icons.storefront_outlined,
          ),
        ShipmentState.preparing => const OrderStatusStyle(
            'Being prepared',
            _green,
            _greenBg,
            Icons.inventory_2_outlined,
          ),
        ShipmentState.rambaArranging => const OrderStatusStyle(
            'Ramba is arranging delivery',
            _green,
            _greenBg,
            Icons.local_shipping_outlined,
          ),
        ShipmentState.onTheWay => const OrderStatusStyle(
            'On the way',
            _green,
            _greenBg,
            Icons.local_shipping_outlined,
          ),
        ShipmentState.withRenter => const OrderStatusStyle(
            'Rented',
            _green,
            _greenBg,
            Icons.event_available_outlined,
          ),
        ShipmentState.completed => const OrderStatusStyle(
            'Completed',
            _green,
            _greenBg,
            Icons.check_circle_outline_rounded,
          ),
        ShipmentState.cancelled => const OrderStatusStyle(
            'Cancelled',
            _grey,
            _greyBg,
            Icons.cancel_outlined,
          ),
      };
}

/// The small coloured pill with the order state.
class OrderStatusChip extends StatelessWidget {
  const OrderStatusChip({super.key, required this.style, required this.scale});

  final OrderStatusStyle style;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 9 * s, vertical: 4 * s),
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        style.label,
        style: rambaText(size: 11.5 * s, color: style.color, weight: 700),
      ),
    );
  }
}

/// A square photo with rounded corners. Uses the item's photo when it is still
/// listed, or the photo saved with the order.
class OrderThumb extends StatelessWidget {
  const OrderThumb({
    super.key,
    required this.productId,
    required this.size,
    this.photo,
  });

  final String productId;
  final double size;
  final String? photo;

  @override
  Widget build(BuildContext context) {
    final product = productById(productId);
    final Widget fallback = ColoredBox(
      color: RambaColors.greenTint,
      child: Icon(
        Icons.chair_alt_outlined,
        size: size * 0.45,
        color: RambaColors.greenText,
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: size,
        height: size,
        child: product != null
            ? ProductImage(product: product, scale: size / 120)
            : photo != null
                ? Image.network(
                    photo!,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stack) => fallback,
                  )
                : fallback,
      ),
    );
  }
}

/// "My orders": everything the logged-in customer has bought, newest first.
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  List<OrderResult>? _orders;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final orders = await orderService.listOrders();
      if (!mounted) return;
      setState(() {
        _orders = orders;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _open(OrderResult order) async {
    await Navigator.of(context).push(
      rambaRoute<void>(OrderDetailScreen(order: order)),
    );
    // The payment may have finished while the details were open.
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    return ShopPage(
      title: 'My orders',
      builder: (context, s, width) {
        final orders = _orders;
        if (_loading && orders == null) {
          return Center(
            child: Semantics(
              label: 'Loading your orders',
              child: const CircularProgressIndicator(
                color: RambaColors.brandGreen,
              ),
            ),
          );
        }
        if (_error != null && orders == null) {
          return _Message(
            s: s,
            icon: Icons.cloud_off_rounded,
            title: 'Could not load your orders',
            body: _error!,
            action: RambaButton(label: 'Try again', onTap: _load),
          );
        }
        if (orders == null || orders.isEmpty) {
          return _Message(
            s: s,
            icon: Icons.receipt_long_outlined,
            title: 'No orders yet',
            body: 'When you place an order, it will show up here.',
            action: RambaButton(
              label: 'Start shopping',
              onTap: () => openHomeTab(context),
            ),
          );
        }
        return RefreshIndicator(
          color: RambaColors.brandGreen,
          onRefresh: _load,
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: EdgeInsets.fromLTRB(14 * s, 8 * s, 14 * s, 24 * s),
            itemCount: orders.length,
            separatorBuilder: (_, _) => SizedBox(height: 12 * s),
            itemBuilder: (context, index) => _OrderCard(
              order: orders[index],
              s: s,
              onTap: () => _open(orders[index]),
            ),
          ),
        );
      },
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.s, required this.onTap});

  final OrderResult order;
  final double s;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final status = OrderStatusStyle.ofOrder(order);
    final date = order.createdAt == null ? '' : formatDate(order.createdAt!);
    final items = order.itemCount == 1 ? '1 item' : '${order.itemCount} items';
    const maxThumbs = 4;
    final shown = order.lines.take(maxThumbs).toList();
    final extra = order.lines.length - shown.length;

    return Semantics(
      button: true,
      excludeSemantics: true,
      label: 'Order ${order.id}, ${status.label}, $items, '
          '${formatFrw(order.totalFrw)}${date.isEmpty ? '' : ', $date'}',
      onTap: onTap,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: GlassCard(
            padding: EdgeInsets.all(14 * s),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        order.id,
                        style: rambaText(
                          size: 15 * s,
                          color: RambaColors.strongText,
                          weight: 700,
                        ),
                      ),
                    ),
                    OrderStatusChip(style: status, scale: s),
                  ],
                ),
                SizedBox(height: 2 * s),
                Text(
                  [if (date.isNotEmpty) date, items].join('  ·  '),
                  style: rambaText(
                    size: 12.4 * s,
                    color: RambaColors.mutedText,
                    weight: 400,
                  ),
                ),
                SizedBox(height: 12 * s),
                Row(
                  children: [
                    for (final line in shown) ...[
                      OrderThumb(
                        productId: line.productId,
                        photo: line.photo,
                        size: 46 * s,
                      ),
                      SizedBox(width: 6 * s),
                    ],
                    if (extra > 0)
                      Text(
                        '+$extra',
                        style: rambaText(
                          size: 13 * s,
                          color: RambaColors.mutedText,
                          weight: 600,
                        ),
                      ),
                    const Spacer(),
                    Text(
                      formatFrw(order.totalFrw),
                      style: rambaText(
                        size: 15 * s,
                        color: RambaColors.greenText,
                        weight: 800,
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 22 * s,
                      color: RambaColors.placeholder,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.s,
    required this.icon,
    required this.title,
    required this.body,
    required this.action,
  });

  final double s;
  final IconData icon;
  final String title;
  final String body;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: 32 * s, vertical: 24 * s),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84 * s,
              height: 84 * s,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: RambaColors.greenTint,
              ),
              child: Icon(icon, size: 38 * s, color: RambaColors.greenText),
            ),
            SizedBox(height: 18 * s),
            Semantics(
              header: true,
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: rambaText(
                  size: 18 * s,
                  color: RambaColors.strongText,
                  weight: 700,
                ),
              ),
            ),
            SizedBox(height: 6 * s),
            Text(
              body,
              textAlign: TextAlign.center,
              style: rambaText(
                size: 13.5 * s,
                color: RambaColors.mutedText,
                weight: 400,
                height: 1.45,
              ),
            ),
            SizedBox(height: 20 * s),
            action,
          ],
        ),
      ),
    );
  }
}
