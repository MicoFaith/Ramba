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

/// Finds a product in the app's catalogue, or null if it is gone.
Product? productById(String id) {
  for (final product in catalog) {
    if (product.id == id) return product;
  }
  return null;
}

/// How an order state is shown: a short label, a colour and an icon.
class OrderStatusStyle {
  const OrderStatusStyle(this.label, this.color, this.background, this.icon);

  final String label;
  final Color color;
  final Color background;
  final IconData icon;

  factory OrderStatusStyle.of(OrderState state) => switch (state) {
        OrderState.paid => const OrderStatusStyle(
            'Paid',
            Color(0xFF1F652D),
            Color(0xFFDCEBDD),
            Icons.check_circle_outline_rounded,
          ),
        OrderState.confirmed => const OrderStatusStyle(
            'Pay on handover',
            Color(0xFF1F652D),
            Color(0xFFDCEBDD),
            Icons.handshake_outlined,
          ),
        OrderState.pendingPayment => const OrderStatusStyle(
            'Waiting for payment',
            Color(0xFF8A5A00),
            Color(0xFFFBEBC8),
            Icons.hourglass_bottom_rounded,
          ),
        OrderState.paymentFailed => const OrderStatusStyle(
            'Payment failed',
            Color(0xFFB02A1D),
            Color(0xFFF8DAD6),
            Icons.error_outline_rounded,
          ),
      };
}

/// The small coloured pill with the order state.
class OrderStatusChip extends StatelessWidget {
  const OrderStatusChip({super.key, required this.state, required this.scale});

  final OrderState state;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final style = OrderStatusStyle.of(state);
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

/// A square product photo with rounded corners.
class OrderThumb extends StatelessWidget {
  const OrderThumb({super.key, required this.productId, required this.size});

  final String productId;
  final double size;

  @override
  Widget build(BuildContext context) {
    final product = productById(productId);
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: size,
        height: size,
        child: product == null
            ? ColoredBox(
                color: RambaColors.greenTint,
                child: Icon(
                  Icons.chair_alt_outlined,
                  size: size * 0.45,
                  color: RambaColors.greenText,
                ),
              )
            : ProductImage(product: product, scale: size / 120),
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
    final status = OrderStatusStyle.of(order.state);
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
                    OrderStatusChip(state: order.state, scale: s),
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
                      OrderThumb(productId: line.productId, size: 46 * s),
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
