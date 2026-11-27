import 'package:material_ui/material_ui.dart';

import '../services/order_service.dart';
import '../state/app_nav.dart';
import '../state/cart.dart';
import '../theme/ramba_theme.dart';
import '../utils/format.dart';
import '../widgets/ramba_button.dart';
import '../widgets/shop_page.dart';
import 'orders_screen.dart';

/// One past order: what was bought, where it goes, how it was paid.
class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({super.key, required this.order});

  final OrderResult order;

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  late OrderResult _order = widget.order;

  @override
  void initState() {
    super.initState();
    // A payment that was waiting may have finished since the list loaded.
    if (_order.state == OrderState.pendingPayment) _refresh();
  }

  Future<void> _refresh() async {
    try {
      final latest = await orderService.fetchOrder(_order.id);
      if (mounted) setState(() => _order = latest);
    } on Object {
      // Keep showing what we have.
    }
  }

  void _orderAgain() {
    var added = 0;
    for (final line in _order.lines) {
      final product = productById(line.productId);
      if (product == null) continue;
      cart.add(product, quantity: line.quantity);
      added++;
    }
    if (added == 0) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('These products are no longer available.'),
          ),
        );
      return;
    }
    openCart(context);
  }

  String get _statusNote {
    switch (_order.state) {
      case OrderState.paid:
        return 'Your payment went through. We will call you to confirm delivery.';
      case OrderState.confirmed:
        return 'Pay when your order is handed over. We will call you to confirm delivery.';
      case OrderState.pendingPayment:
        return 'Approve the payment on your phone with your MoMo PIN.';
      case OrderState.paymentFailed:
        return _order.reason ?? 'The payment was not approved. No money was taken.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    final status = OrderStatusStyle.of(order.state);

    return ShopPage(
      title: order.id,
      bottom: BottomBar(
        child: SafeArea(
          top: false,
          child: RambaButton(
            label: 'Order again',
            icon: Icons.replay_rounded,
            onTap: _orderAgain,
          ),
        ),
      ),
      builder: (context, s, width) => ListView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(14 * s, 8 * s, 14 * s, 24 * s),
        children: [
          GlassCard(
            padding: EdgeInsets.all(16 * s),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42 * s,
                  height: 42 * s,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: status.background,
                  ),
                  child: Icon(status.icon, size: 22 * s, color: status.color),
                ),
                SizedBox(width: 12 * s),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        status.label,
                        style: rambaText(
                          size: 16 * s,
                          color: status.color,
                          weight: 700,
                        ),
                      ),
                      SizedBox(height: 3 * s),
                      Text(
                        _statusNote,
                        style: rambaText(
                          size: 12.8 * s,
                          color: RambaColors.mutedText,
                          weight: 400,
                          height: 1.4,
                        ),
                      ),
                      if (order.testMode && order.isMomo) ...[
                        SizedBox(height: 6 * s),
                        Text(
                          'Test mode: no real money moves.',
                          style: rambaText(
                            size: 12 * s,
                            color: const Color(0xFF6B4E00),
                            weight: 600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 12 * s),
          _SectionTitle('Items', s),
          GlassCard(
            padding: EdgeInsets.symmetric(horizontal: 14 * s, vertical: 6 * s),
            child: Column(
              children: [
                for (var i = 0; i < order.lines.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: RambaColors.divider),
                  _LineRow(line: order.lines[i], s: s),
                ],
              ],
            ),
          ),
          SizedBox(height: 12 * s),
          _SectionTitle('Details', s),
          GlassCard(
            padding: EdgeInsets.all(16 * s),
            child: Column(
              children: [
                if (order.createdAt != null)
                  _Detail('Placed', formatDateTime(order.createdAt!), s),
                _Detail(
                  'Payment',
                  order.isMomo ? 'MTN Mobile Money' : 'Pay on handover',
                  s,
                ),
                if (order.customerName.isNotEmpty)
                  _Detail('Name', order.customerName, s),
                if (order.phone.isNotEmpty) _Detail('Phone', order.phone, s),
                if (order.address.isNotEmpty)
                  _Detail('Deliver to', order.address, s),
                Divider(height: 20 * s, color: RambaColors.divider),
                _Detail('Total', formatFrw(order.totalFrw), s, bold: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, this.s);

  final String text;
  final double s;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(4 * s, 0, 0, 8 * s),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: rambaText(
            size: 14 * s,
            color: RambaColors.strongText,
            weight: 700,
          ),
        ),
      ),
    );
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow({required this.line, required this.s});

  final OrderLineInfo line;
  final double s;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 10 * s),
      child: Row(
        children: [
          OrderThumb(productId: line.productId, size: 56 * s),
          SizedBox(width: 12 * s),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line.name,
                  style: rambaText(
                    size: 14 * s,
                    color: RambaColors.strongText,
                    weight: 600,
                  ),
                ),
                SizedBox(height: 2 * s),
                Text(
                  // Non-breaking spaces keep "FRW 250,000" on one line.
                  '${line.quantity} × ${formatFrw(line.unitPriceFrw).replaceAll(' ', '\u00A0')}',
                  style: rambaText(
                    size: 12.4 * s,
                    color: RambaColors.mutedText,
                    weight: 400,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 8 * s),
          Text(
            formatFrw(line.totalFrw),
            style: rambaText(
              size: 13.5 * s,
              color: RambaColors.greenText,
              weight: 700,
            ),
          ),
        ],
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail(this.label, this.value, this.s, {this.bold = false});

  final String label;
  final String value;
  final double s;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4 * s),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 88 * s,
            child: Text(
              label,
              style: rambaText(
                size: 13 * s,
                color: RambaColors.mutedText,
                weight: 400,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: rambaText(
                size: 14 * s,
                color: bold ? RambaColors.greenText : RambaColors.strongText,
                weight: bold ? 800 : 600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
