import 'package:material_ui/material_ui.dart';

import '../services/api_client.dart';
import '../services/market_service.dart';
import '../services/order_service.dart';
import '../state/app_nav.dart';
import '../state/cart.dart';
import '../state/listings.dart';
import '../theme/ramba_theme.dart';
import '../utils/format.dart';
import '../widgets/ramba_button.dart';
import '../widgets/shop_page.dart';
import 'orders_screen.dart';
import '../data/products.dart';

/// One order: where each part is, what was bought or rented, and what the
/// customer can do next (confirm they received it, or cancel before it ships).
class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({super.key, required this.order});

  final OrderResult order;

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  late OrderResult _order = widget.order;
  String? _busyShipment;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Things may have moved on since the list loaded.
    _refresh();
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
      if (line.isRent || line.isDonation) continue;
      final product = productById(line.productId);
      if (product == null || !product.available || !product.canBuy) continue;
      cart.add(product, quantity: line.quantity);
      added++;
    }
    if (added == 0) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('These items are no longer available.'),
          ),
        );
      return;
    }
    openCart(context);
  }

  Future<void> _rate(OrderLineInfo line) async {
    final result = await showDialog<(int, String)>(
      context: context,
      builder: (context) => _RateDialog(itemName: line.name),
    );
    if (result == null || !mounted) return;
    try {
      await marketService.submitReview(line.productId, result.$1, result.$2);
      listings.refresh();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Thanks for your review.')));
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _error = e is ApiException ? e.message : 'Could not send your review. Try again.');
    }
  }

  bool get _canOrderAgain => _order.lines.any((l) => !l.isRent && !l.isDonation);

  Future<void> _act(ShipmentInfo shipment, String action) async {
    final received = action == 'received';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: RambaColors.authBackground,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          received ? 'Did it arrive?' : 'Cancel this order?',
          style: rambaText(size: 18, color: RambaColors.strongText, weight: 700),
        ),
        content: Text(
          received
              ? 'Only confirm once you have the item and are happy with it. '
                  'Ramba then pays the seller.'
              : 'You will get your money back by MTN Mobile Money.',
          style: rambaText(
            size: 14,
            color: RambaColors.mutedText,
            weight: 400,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              'Not now',
              style: rambaText(
                size: 14,
                color: RambaColors.mutedText,
                weight: 600,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              received ? 'Yes, I got it' : 'Cancel order',
              style: rambaText(
                size: 14,
                color: received ? RambaColors.greenText : RambaColors.error,
                weight: 600,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _busyShipment = shipment.id;
      _error = null;
    });
    try {
      final updated =
          await orderService.shipmentAction(_order.id, shipment.id, action);
      if (!mounted) return;
      setState(() {
        _order = updated;
        _busyShipment = null;
      });
    } on OrderException catch (e) {
      if (!mounted) return;
      setState(() {
        _busyShipment = null;
        _error = e.message;
      });
    }
  }

  String get _statusNote {
    switch (_order.state) {
      case OrderState.pendingPayment:
        return 'Approve the payment on your phone with your MoMo PIN.';
      case OrderState.paymentFailed:
        return _order.reason ??
            'The payment was not approved. No money was taken.';
      case OrderState.cancelled:
        return 'This order was cancelled. Any money paid is being returned '
            'to your MoMo number.';
      case OrderState.confirmed:
        return 'Your organisation claimed this donation. The giver or Ramba '
            'will deliver it.';
      case OrderState.paid:
        return 'Your payment is safe with Ramba. The seller only gets paid '
            'after you confirm you received your item.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    final status = OrderStatusStyle.ofOrder(order);
    final hasShipments = order.shipments.isNotEmpty &&
        order.state != OrderState.pendingPayment &&
        order.state != OrderState.paymentFailed;

    return ShopPage(
      title: order.id,
      bottom: _canOrderAgain
          ? BottomBar(
              child: SafeArea(
                top: false,
                child: RambaButton(
                  label: 'Order again',
                  icon: Icons.replay_rounded,
                  onTap: _orderAgain,
                ),
              ),
            )
          : null,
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
          if (_error != null) ...[
            SizedBox(height: 10 * s),
            Semantics(
              liveRegion: true,
              child: Container(
                width: double.infinity,
                padding: EdgeInsets.all(12 * s),
                decoration: BoxDecoration(
                  color: const Color(0xFFFBE9E7),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  _error!,
                  style: rambaText(
                    size: 12.8 * s,
                    color: RambaColors.error,
                    weight: 500,
                    height: 1.35,
                  ),
                ),
              ),
            ),
          ],
          if (hasShipments) ...[
            SizedBox(height: 12 * s),
            _SectionTitle('Delivery', s),
            for (final shipment in order.shipments) ...[
              _ShipmentCard(
                order: order,
                shipment: shipment,
                s: s,
                busy: _busyShipment == shipment.id,
                onAction: (action) => _act(shipment, action),
                onRate: _rate,
              ),
              SizedBox(height: 10 * s),
            ],
          ] else ...[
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
          ],
          SizedBox(height: 2 * s),
          _SectionTitle('Details', s),
          GlassCard(
            padding: EdgeInsets.all(16 * s),
            child: Column(
              children: [
                if (order.createdAt != null)
                  _Detail('Placed', formatDateTime(order.createdAt!), s),
                _Detail(
                  'Payment',
                  order.isDonation ? 'Free donation' : 'MTN Mobile Money',
                  s,
                ),
                if (order.customerName.isNotEmpty)
                  _Detail('Name', order.customerName, s),
                if (order.phone.isNotEmpty) _Detail('Phone', order.phone, s),
                if (order.address.isNotEmpty)
                  _Detail('Deliver to', order.address, s),
                if (order.depositFrw > 0) ...[
                  Divider(height: 20 * s, color: RambaColors.divider),
                  _Detail(
                    'Rental fee',
                    formatFrw(order.totalFrw - order.depositFrw),
                    s,
                  ),
                  _Detail(
                    'Deposit',
                    '${formatFrw(order.depositFrw)} (refundable)',
                    s,
                  ),
                ],
                Divider(height: 20 * s, color: RambaColors.divider),
                _Detail(
                  'Total',
                  order.isDonation ? 'Free' : formatFrw(order.totalFrw),
                  s,
                  bold: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One seller's part of the order: its steps, its items and its buttons.
class _ShipmentCard extends StatelessWidget {
  const _ShipmentCard({
    required this.order,
    required this.shipment,
    required this.s,
    required this.busy,
    required this.onAction,
    required this.onRate,
  });

  final OrderResult order;
  final ShipmentInfo shipment;
  final double s;
  final bool busy;
  final void Function(String action) onAction;
  final void Function(OrderLineInfo line) onRate;

  /// When the delivery first reached any of these steps.
  DateTime? _at(Set<ShipmentState> states) {
    for (final step in shipment.history) {
      if (states.contains(step.state)) return step.at;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final lines = order.linesOf(shipment);
    final rented = lines.any((l) => l.isRent);
    final style = OrderStatusStyle.ofShipment(shipment.state);
    final steps = [
      'Paid',
      'Seller accepted',
      'On the way',
      if (rented) 'With you' else 'Received',
      if (rented) 'Returned',
    ];
    final times = [
      _at({ShipmentState.awaitingSeller, ShipmentState.rambaArranging}),
      _at({ShipmentState.preparing, ShipmentState.rambaArranging}),
      _at({ShipmentState.onTheWay}),
      if (rented)
        _at({ShipmentState.withRenter})
      else
        _at({ShipmentState.completed}),
      if (rented) _at({ShipmentState.completed}),
    ];
    final done = switch (shipment.state) {
      ShipmentState.awaitingPayment => -1,
      ShipmentState.awaitingSeller => 0,
      ShipmentState.preparing || ShipmentState.rambaArranging => 1,
      ShipmentState.onTheWay => 2,
      ShipmentState.withRenter => 3,
      ShipmentState.completed => steps.length - 1,
      ShipmentState.cancelled => -1,
    };
    final cancelled = shipment.state == ShipmentState.cancelled;

    return GlassCard(
      padding: EdgeInsets.all(14 * s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'From ${shipment.sellerName}',
                  style: rambaText(
                    size: 14.5 * s,
                    color: RambaColors.strongText,
                    weight: 700,
                  ),
                ),
              ),
              OrderStatusChip(style: style, scale: s),
            ],
          ),
          SizedBox(height: 2 * s),
          Text(
            shipment.deliveryByRamba
                ? 'Delivered by Ramba'
                : 'Delivered by the seller',
            style: rambaText(
              size: 12.2 * s,
              color: RambaColors.mutedText,
              weight: 400,
            ),
          ),
          SizedBox(height: 8 * s),
          for (var i = 0; i < lines.length; i++) ...[
            if (i > 0) Divider(height: 1, color: RambaColors.divider),
            _LineRow(line: lines[i], s: s),
          ],
          SizedBox(height: 6 * s),
          if (cancelled)
            Text(
              shipment.note?.isNotEmpty == true
                  ? shipment.note!
                  : 'Cancelled. Your money is being returned.',
              style: rambaText(
                size: 12.6 * s,
                color: RambaColors.mutedText,
                weight: 500,
                height: 1.4,
              ),
            )
          else
            for (var i = 0; i < steps.length; i++)
              _Step(
                label: steps[i],
                time: i <= done && times[i] != null
                    ? formatDateTime(times[i]!)
                    : null,
                state: i <= done
                    ? _StepState.done
                    : i == done + 1
                        ? _StepState.current
                        : _StepState.later,
                last: i == steps.length - 1,
                s: s,
              ),
          if (shipment.state == ShipmentState.withRenter &&
              shipment.rentEndsAt != null) ...[
            SizedBox(height: 8 * s),
            Text(
              'Hand it back by ${formatDate(shipment.rentEndsAt!)}. '
              'Your deposit is returned once the seller has it back.',
              style: rambaText(
                size: 12.4 * s,
                color: RambaColors.mutedText,
                weight: 500,
                height: 1.4,
              ),
            ),
          ],
          if (shipment.actions.contains('received')) ...[
            SizedBox(height: 12 * s),
            RambaButton(
              label: 'I received it',
              icon: Icons.check_rounded,
              loading: busy,
              onTap: busy ? null : () => onAction('received'),
            ),
          ],
          if (shipment.state == ShipmentState.completed)
            for (final line in lines)
              if (!line.isDonation) ...[
                SizedBox(height: 10 * s),
                RambaButton(
                  label: 'Rate ${line.name}',
                  icon: Icons.star_outline_rounded,
                  secondary: true,
                  onTap: () => onRate(line),
                ),
              ],
          if (shipment.actions.contains('cancel')) ...[
            SizedBox(height: 10 * s),
            RambaButton(
              label: 'Cancel and get a refund',
              secondary: true,
              onTap: busy ? null : () => onAction('cancel'),
            ),
          ],
        ],
      ),
    );
  }
}

enum _StepState { done, current, later }

class _Step extends StatelessWidget {
  const _Step({
    required this.label,
    required this.state,
    required this.last,
    required this.s,
    this.time,
  });

  final String? time;
  final String label;
  final _StepState state;
  final bool last;
  final double s;

  @override
  Widget build(BuildContext context) {
    final done = state == _StepState.done;
    final current = state == _StepState.current;
    return Semantics(
      label: '$label, ${done ? 'done' : current ? 'next' : 'later'}',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 18 * s,
                height: 18 * s,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: done ? RambaColors.brandGreen : Colors.white,
                  border: Border.all(
                    color: done || current
                        ? RambaColors.brandGreen
                        : RambaColors.divider,
                    width: 1.6,
                  ),
                ),
                child: done
                    ? Icon(Icons.check_rounded, size: 12 * s, color: Colors.white)
                    : null,
              ),
              if (!last)
                Container(
                  width: 2,
                  height: (time != null ? 26 : 14) * s,
                  color: done ? RambaColors.brandGreen : RambaColors.divider,
                ),
            ],
          ),
          SizedBox(width: 10 * s),
          Padding(
            padding: EdgeInsets.only(top: 1 * s),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: rambaText(
                    size: 13 * s,
                    color: state == _StepState.later
                        ? RambaColors.mutedText
                        : RambaColors.strongText,
                    weight: current ? 700 : 500,
                  ),
                ),
                if (time != null)
                  Text(
                    time!,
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

  String get _detail {
    final price = formatFrw(line.unitPriceFrw).replaceAll(' ', '\u00A0');
    if (line.isDonation) return 'Free donation';
    if (line.isRent) {
      final days = line.rentDays ?? 1;
      return 'Rent for $days ${days == 1 ? 'day' : 'days'}'
          '${line.quantity > 1 ? ' \u00D7 ${line.quantity}' : ''}, '
          'deposit ${formatFrw(line.depositFrw).replaceAll(' ', '\u00A0')}';
    }
    // Non-breaking spaces keep "FRW 250,000" on one line.
    return '${line.quantity} \u00D7 $price';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 10 * s),
      child: Row(
        children: [
          OrderThumb(
            productId: line.productId,
            photo: line.photo,
            size: 56 * s,
          ),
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
                  _detail,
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
            line.isDonation ? 'Free' : formatFrw(line.totalFrw),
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

/// Asks for 1 to 5 stars and an optional comment.
class _RateDialog extends StatefulWidget {
  const _RateDialog({required this.itemName});

  final String itemName;

  @override
  State<_RateDialog> createState() => _RateDialogState();
}

class _RateDialogState extends State<_RateDialog> {
  int _stars = 0;
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: RambaColors.authBackground,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(
        'Rate ${widget.itemName}',
        style: rambaText(size: 18, color: RambaColors.strongText, weight: 700),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 1; i <= 5; i++)
                Semantics(
                  button: true,
                  selected: _stars == i,
                  label: '$i ${i == 1 ? 'star' : 'stars'}',
                  excludeSemantics: true,
                  onTap: () => setState(() => _stars = i),
                  child: InkResponse(
                    radius: 24,
                    onTap: () => setState(() => _stars = i),
                    child: SizedBox(
                      width: 44,
                      height: 48,
                      child: Icon(
                        i <= _stars
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        size: 34,
                        color: const Color(0xFFF2A81D),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _comment,
            maxLines: 3,
            maxLength: 500,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'What was it like? (optional)',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            'Not now',
            style: rambaText(
              size: 14,
              color: RambaColors.mutedText,
              weight: 600,
            ),
          ),
        ),
        TextButton(
          onPressed: _stars == 0
              ? null
              : () => Navigator.of(context).pop((_stars, _comment.text.trim())),
          child: Text(
            'Send review',
            style: rambaText(
              size: 14,
              color: _stars == 0 ? RambaColors.placeholder : RambaColors.greenText,
              weight: 600,
            ),
          ),
        ),
      ],
    );
  }
}