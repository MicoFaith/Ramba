import 'package:material_ui/material_ui.dart';

import '../data/products.dart';
import '../navigation/ramba_route.dart';
import '../services/api_client.dart';
import '../services/market_service.dart';
import '../services/order_service.dart';
import '../state/listings.dart';
import '../state/session.dart';
import '../theme/ramba_theme.dart';
import '../utils/format.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/product_widgets.dart' show ProductImage;
import '../widgets/ramba_button.dart';
import '../widgets/ramba_field.dart';
import '../widgets/shop_page.dart';
import 'orders_screen.dart' show OrderStatusChip, OrderStatusStyle;
import 'org_register_screen.dart';
import 'post_item_screen.dart';

/// "Sell on Ramba": post items, answer the people who want them, and see what
/// you have earned.
class SellScreen extends StatefulWidget {
  const SellScreen({super.key});

  @override
  State<SellScreen> createState() => _SellScreenState();
}

class _SellScreenState extends State<SellScreen> {
  List<SaleInfo>? _sales;
  List<Product>? _mine;
  Earnings? _earnings;
  String? _error;
  bool _loading = true;
  String? _busy;
  String? _actionError;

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
      final results = await Future.wait<Object>([
        marketService.listSales(),
        marketService.myListings(),
        marketService.earnings(),
      ]);
      if (!mounted) return;
      setState(() {
        _sales = results[0] as List<SaleInfo>;
        _mine = results[1] as List<Product>;
        _earnings = results[2] as Earnings;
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

  Future<void> _post() async {
    final posted = await Navigator.of(context).push<bool>(
      rambaRoute<bool>(const PostItemScreen()),
    );
    if (posted == true && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Your item is live.')));
      _load();
    }
  }

  Future<void> _act(SaleInfo sale, String action) async {
    final copy = switch (action) {
      'accept' => (
          'Accept this order?',
          sale.deliveryByRamba
              ? 'Ramba will collect the item from you and deliver it.'
              : 'You will deliver it yourself. We will show you the buyer\'s address.',
          'Accept',
          false,
        ),
      'decline' => (
          'Decline this order?',
          'The buyer is refunded in full and the item goes back on sale.',
          'Decline',
          true,
        ),
      'dispatch' => (
          'Mark as sent?',
          'Only do this once the item is on its way to the buyer.',
          'It is on the way',
          false,
        ),
      _ => (
          'Did it come back?',
          'The renter\'s deposit is returned and your payment is released.',
          'Yes, I have it',
          false,
        ),
    };
    final ok = await confirmAction(
      context,
      title: copy.$1,
      body: copy.$2,
      confirmLabel: copy.$3,
      destructive: copy.$4,
    );
    if (!ok || !mounted) return;

    setState(() {
      _busy = '${sale.orderId}/${sale.shipmentId}';
      _actionError = null;
    });
    try {
      await marketService.saleAction(sale.orderId, sale.shipmentId, action);
      listings.refresh();
      if (!mounted) return;
      setState(() => _busy = null);
      await _load();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = null;
        _actionError = e.message;
      });
    }
  }

  Future<void> _remove(Product product) async {
    final ok = await confirmAction(
      context,
      title: 'Remove ${product.name}?',
      body: 'It will no longer be shown to buyers.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await marketService.removeListing(product.id);
      listings.refresh();
      if (mounted) await _load();
    } on ApiException catch (e) {
      if (mounted) setState(() => _actionError = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ShopPage(
      title: 'Sell on Ramba',
      bottom: BottomBar(
        child: SafeArea(
          top: false,
          child: RambaButton(
            label: 'Post an item',
            icon: Icons.add_rounded,
            onTap: _post,
          ),
        ),
      ),
      builder: (context, s, width) {
        if (_loading && _sales == null) {
          return Center(
            child: Semantics(
              label: 'Loading',
              child: const CircularProgressIndicator(
                color: RambaColors.brandGreen,
              ),
            ),
          );
        }
        if (_error != null && _sales == null) {
          return Center(
            child: Padding(
              padding: EdgeInsets.all(32 * s),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: rambaText(
                      size: 14 * s,
                      color: RambaColors.mutedText,
                      weight: 400,
                    ),
                  ),
                  SizedBox(height: 16 * s),
                  RambaButton(label: 'Try again', onTap: _load),
                ],
              ),
            ),
          );
        }
        final sales = _sales ?? const <SaleInfo>[];
        final mine = _mine ?? const <Product>[];
        final needsYou = sales.where((x) => x.actions.isNotEmpty).toList();
        final others = sales.where((x) => x.actions.isEmpty).toList();
        return RefreshIndicator(
          color: RambaColors.brandGreen,
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: EdgeInsets.fromLTRB(14 * s, 8 * s, 14 * s, 24 * s),
            children: [
              if (_earnings != null) _EarningsCard(earnings: _earnings!, s: s),
              SizedBox(height: 14 * s),
              _OrgCard(s: s),
              if (_actionError != null) ...[
                SizedBox(height: 12 * s),
                ErrorBox(_actionError!, scale: s),
              ],
              SizedBox(height: 18 * s),
              _Heading('Orders to handle', s, count: needsYou.length),
              if (needsYou.isEmpty)
                _Empty(
                  icon: Icons.inbox_outlined,
                  text: sales.isEmpty
                      ? 'When someone buys or rents your item, it shows up here.'
                      : 'Nothing needs you right now.',
                  s: s,
                ),
              for (final sale in needsYou) ...[
                _SaleCard(
                  sale: sale,
                  s: s,
                  busy: _busy == '${sale.orderId}/${sale.shipmentId}',
                  onAction: (a) => _act(sale, a),
                ),
                SizedBox(height: 10 * s),
              ],
              if (others.isNotEmpty) ...[
                SizedBox(height: 8 * s),
                _Heading('Other orders', s),
                for (final sale in others) ...[
                  _SaleCard(sale: sale, s: s, busy: false, onAction: (_) {}),
                  SizedBox(height: 10 * s),
                ],
              ],
              SizedBox(height: 10 * s),
              _Heading('My items', s, count: mine.length),
              if (mine.isEmpty)
                _Empty(
                  icon: Icons.sell_outlined,
                  text: 'You have not posted anything yet.',
                  s: s,
                ),
              for (final product in mine) ...[
                _MyItem(product: product, s: s, onRemove: () => _remove(product)),
                SizedBox(height: 10 * s),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text, this.s, {this.count});

  final String text;
  final double s;
  final int? count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(4 * s, 0, 0, 8 * s),
      child: Semantics(
        header: true,
        child: Text(
          count == null || count == 0 ? text : '$text ($count)',
          style: rambaText(
            size: 15 * s,
            color: RambaColors.strongText,
            weight: 700,
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.icon, required this.text, required this.s});

  final IconData icon;
  final String text;
  final double s;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: EdgeInsets.all(16 * s),
      child: Row(
        children: [
          Icon(icon, size: 24 * s, color: RambaColors.greenText),
          SizedBox(width: 12 * s),
          Expanded(
            child: Text(
              text,
              style: rambaText(
                size: 13 * s,
                color: RambaColors.mutedText,
                weight: 400,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EarningsCard extends StatelessWidget {
  const _EarningsCard({required this.earnings, required this.s});

  final Earnings earnings;
  final double s;

  @override
  Widget build(BuildContext context) {
    Widget cell(String label, int amount, {bool strong = false}) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  formatFrw(amount),
                  style: rambaText(
                    size: 15 * s,
                    color: strong ? RambaColors.greenText : RambaColors.strongText,
                    weight: 800,
                  ),
                ),
              ),
              SizedBox(height: 2 * s),
              Text(
                label,
                style: rambaText(
                  size: 11.5 * s,
                  color: RambaColors.mutedText,
                  weight: 500,
                ),
              ),
            ],
          ),
        );
    return GlassCard(
      padding: EdgeInsets.all(16 * s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Your earnings',
            style: rambaText(
              size: 14 * s,
              color: RambaColors.strongText,
              weight: 700,
            ),
          ),
          SizedBox(height: 12 * s),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              cell('Waiting for delivery', earnings.onHoldFrw),
              cell('Being sent to you', earnings.pendingFrw, strong: true),
              cell('Paid to you', earnings.paidFrw),
            ],
          ),
          SizedBox(height: 12 * s),
          Text(
            'Buyers pay Ramba. After delivery is confirmed, Ramba keeps '
            '${earnings.feePercent}% and sends the rest to '
            '${earnings.payoutPhone ?? 'your MTN number'}.',
            style: rambaText(
              size: 12 * s,
              color: RambaColors.mutedText,
              weight: 400,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

/// Shows whether the account is an organisation, or offers to register one.
class _OrgCard extends StatelessWidget {
  const _OrgCard({required this.s});

  final double s;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final org = session.user?.org;
        final title = org == null
            ? 'Are you a school, church or charity?'
            : org.verified
                ? '${org.name} can claim donations'
                : '${org.name} is waiting for approval';
        final text = org == null
            ? 'Register to claim donated furniture and equipment for free.'
            : org.verified
                ? 'Look for items marked Free on the home screen.'
                : 'Ramba is checking your details.';
        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: org == null
                ? () => Navigator.of(context).push(
                      rambaRoute<void>(const OrgRegisterScreen()),
                    )
                : null,
            child: GlassCard(
              padding: EdgeInsets.all(14 * s),
              child: Row(
                children: [
                  Icon(
                    Icons.volunteer_activism_outlined,
                    size: 24 * s,
                    color: RambaColors.greenText,
                  ),
                  SizedBox(width: 12 * s),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: rambaText(
                            size: 13.5 * s,
                            color: RambaColors.strongText,
                            weight: 700,
                          ),
                        ),
                        Text(
                          text,
                          style: rambaText(
                            size: 12 * s,
                            color: RambaColors.mutedText,
                            weight: 400,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (org == null)
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 22 * s,
                      color: RambaColors.placeholder,
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SaleCard extends StatelessWidget {
  const _SaleCard({
    required this.sale,
    required this.s,
    required this.busy,
    required this.onAction,
  });

  final SaleInfo sale;
  final double s;
  final bool busy;
  final void Function(String action) onAction;

  String get _lines => sale.lines.map((l) {
        final days = l.rentDays;
        final rent = days == null ? '' : ' (rent ${days}d)';
        return '${l.quantity} \u00D7 ${l.name}$rent';
      }).join(', ');

  String get _next {
    switch (sale.state) {
      case ShipmentState.awaitingSeller:
        return 'The buyer has paid Ramba. Accept to go ahead.';
      case ShipmentState.preparing:
        return 'Deliver it to the buyer, then tap "Mark as sent".';
      case ShipmentState.rambaArranging:
        return 'Ramba will collect it from you. Keep it ready.';
      case ShipmentState.onTheWay:
        return 'On its way. You are paid when the buyer confirms.';
      case ShipmentState.withRenter:
        return 'With the renter. Tap "Got it back" when it is returned.';
      case ShipmentState.completed:
        return sale.isDonation ? 'Delivered. Thank you for giving.' : 'Done. Your payment is on its way.';
      case ShipmentState.cancelled:
        return 'Cancelled. The buyer was refunded.';
      case ShipmentState.awaitingPayment:
        return 'Waiting for the buyer to pay.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final style = sale.state == ShipmentState.awaitingSeller
        ? const OrderStatusStyle(
            'Needs your answer',
            Color(0xFF8A5A00),
            Color(0xFFFBEBC8),
            Icons.storefront_outlined,
          )
        : OrderStatusStyle.ofShipment(sale.state);
    final buyer = sale.buyer;
    return GlassCard(
      padding: EdgeInsets.all(14 * s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  sale.orderId,
                  style: rambaText(
                    size: 14 * s,
                    color: RambaColors.strongText,
                    weight: 700,
                  ),
                ),
              ),
              OrderStatusChip(style: style, scale: s),
            ],
          ),
          SizedBox(height: 4 * s),
          Text(
            _lines,
            style: rambaText(
              size: 13.5 * s,
              color: RambaColors.strongText,
              weight: 600,
              height: 1.35,
            ),
          ),
          SizedBox(height: 6 * s),
          Text(
            sale.isDonation
                ? 'Free donation'
                : 'You receive ${formatFrw(sale.netFrw)}'
                    '${sale.feeFrw > 0 ? ' (Ramba keeps ${formatFrw(sale.feeFrw)}, ${sale.feePercent}%)' : ''}'
                    '${sale.depositFrw > 0 ? '. Deposit ${formatFrw(sale.depositFrw)} goes back to the renter.' : ''}',
            style: rambaText(
              size: 12.4 * s,
              color: RambaColors.greenText,
              weight: 600,
              height: 1.35,
            ),
          ),
          SizedBox(height: 4 * s),
          Text(
            sale.deliveryByRamba ? 'Ramba delivers.' : 'You deliver.',
            style: rambaText(
              size: 12.2 * s,
              color: RambaColors.mutedText,
              weight: 500,
            ),
          ),
          if (buyer != null) ...[
            SizedBox(height: 8 * s),
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(10 * s),
              decoration: BoxDecoration(
                color: RambaColors.greenTint,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Deliver to ${buyer.name}\n${buyer.address}\nPhone ${buyer.phone}',
                style: rambaText(
                  size: 12.6 * s,
                  color: RambaColors.strongText,
                  weight: 500,
                  height: 1.4,
                ),
              ),
            ),
          ],
          SizedBox(height: 8 * s),
          Text(
            _next,
            style: rambaText(
              size: 12.2 * s,
              color: RambaColors.mutedText,
              weight: 400,
              height: 1.4,
            ),
          ),
          if (sale.actions.isNotEmpty) SizedBox(height: 12 * s),
          if (sale.actions.contains('accept'))
            Row(
              children: [
                Expanded(
                  child: RambaButton(
                    label: 'Decline',
                    secondary: true,
                    onTap: busy ? null : () => onAction('decline'),
                  ),
                ),
                SizedBox(width: 10 * s),
                Expanded(
                  child: RambaButton(
                    label: 'Accept',
                    loading: busy,
                    onTap: busy ? null : () => onAction('accept'),
                  ),
                ),
              ],
            ),
          if (sale.actions.contains('dispatch'))
            RambaButton(
              label: 'Mark as sent',
              icon: Icons.local_shipping_outlined,
              loading: busy,
              onTap: busy ? null : () => onAction('dispatch'),
            ),
          if (sale.actions.contains('returned'))
            RambaButton(
              label: 'Got it back',
              icon: Icons.assignment_return_outlined,
              loading: busy,
              onTap: busy ? null : () => onAction('returned'),
            ),
        ],
      ),
    );
  }
}

class _MyItem extends StatelessWidget {
  const _MyItem({required this.product, required this.s, required this.onRemove});

  final Product product;
  final double s;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: EdgeInsets.all(10 * s),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 56 * s,
              height: 56 * s,
              child: ProductImage(product: product, scale: s * 0.5),
            ),
          ),
          SizedBox(width: 12 * s),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: rambaText(
                    size: 14 * s,
                    color: RambaColors.strongText,
                    weight: 600,
                  ),
                ),
                Text(
                  '${product.badge ?? 'For sale'} \u00B7 ${product.priceLabel} \u00B7 ${product.available ? 'In stock' : 'Sold out'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: rambaText(
                    size: 12 * s,
                    color: RambaColors.mutedText,
                    weight: 400,
                  ),
                ),
              ],
            ),
          ),
          Semantics(
            button: true,
            label: 'Remove ${product.name}',
            excludeSemantics: true,
            onTap: onRemove,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onRemove,
              child: SizedBox(
                width: 44,
                height: 44,
                child: Icon(
                  Icons.delete_outline_rounded,
                  size: 22 * s,
                  color: RambaColors.error,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
