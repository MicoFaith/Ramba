import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../services/order_service.dart';
import '../theme/ramba_theme.dart';
import '../utils/format.dart';
import '../widgets/ramba_button.dart';
import '../widgets/shop_page.dart';

/// "Check your phone": shown while the customer approves the MTN MoMo payment
/// with their PIN. Asks the server every few seconds. Pops with the paid
/// order, or with null if the person goes back.
class PaymentScreen extends StatefulWidget {
  const PaymentScreen({
    super.key,
    required this.order,
    required this.phone,
    this.pollEvery = const Duration(seconds: 3),
    this.giveUpAfter = const Duration(minutes: 3),
  });

  final OrderResult order;

  /// The number the prompt was sent to, for display.
  final String phone;
  final Duration pollEvery;
  final Duration giveUpAfter;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  Timer? _timer;
  late final DateTime _startedAt = DateTime.now();
  String? _failure;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(widget.pollEvery, (_) => _check());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _check() async {
    if (_checking || _failure != null) return;
    _checking = true;
    try {
      final latest = await orderService.fetchOrder(widget.order.id);
      if (!mounted) return;
      switch (latest.state) {
        case OrderState.paid:
        case OrderState.confirmed:
          _timer?.cancel();
          Navigator.of(context).pop(latest);
          return;
        case OrderState.cancelled:
        case OrderState.paymentFailed:
          _fail(latest.reason ?? 'The payment was not approved.');
          return;
        case OrderState.pendingPayment:
          break;
      }
    } on OrderException {
      // A weak connection: keep waiting and ask again.
    } finally {
      _checking = false;
    }
    if (mounted &&
        _failure == null &&
        DateTime.now().difference(_startedAt) > widget.giveUpAfter) {
      _fail('We did not get your approval in time.');
    }
  }

  void _fail(String reason) {
    _timer?.cancel();
    setState(() => _failure = reason);
  }

  @override
  Widget build(BuildContext context) {
    final failed = _failure != null;

    return ShopPage(
      title: 'MTN Mobile Money',
      builder: (context, s, width) => Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: 24 * s, vertical: 16 * s),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 92 * s,
                height: 92 * s,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: failed ? const Color(0xFFFBE9E7) : RambaColors.greenTint,
                ),
                child: Icon(
                  failed ? Icons.error_outline_rounded : Icons.phone_android_rounded,
                  size: 44 * s,
                  color: failed ? RambaColors.error : RambaColors.greenText,
                ),
              ),
              SizedBox(height: 22 * s),
              Semantics(
                header: true,
                liveRegion: true,
                child: Text(
                  failed ? 'Payment not completed' : 'Check your phone',
                  textAlign: TextAlign.center,
                  style: rambaText(
                    size: 22 * s,
                    color: RambaColors.strongText,
                    weight: 800,
                    letterSpacing: -0.4,
                  ),
                ),
              ),
              SizedBox(height: 10 * s),
              Text(
                failed
                    ? _failure!
                    : 'We sent a request for ${formatFrw(widget.order.totalFrw)} '
                        'to ${widget.phone}. Enter your MoMo PIN on your phone to approve it.',
                textAlign: TextAlign.center,
                style: rambaText(
                  size: 14 * s,
                  color: RambaColors.mutedText,
                  weight: 400,
                  height: 1.5,
                ),
              ),
              SizedBox(height: 22 * s),
              if (!failed) ...[
                const SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: RambaColors.brandGreen,
                  ),
                ),
                SizedBox(height: 12 * s),
                Text(
                  'Waiting for your approval',
                  style: rambaText(
                    size: 13 * s,
                    color: RambaColors.greenText,
                    weight: 600,
                  ),
                ),
                SizedBox(height: 6 * s),
                Text(
                  'Order ${widget.order.id}',
                  style: rambaText(
                    size: 12 * s,
                    color: RambaColors.mutedText,
                    weight: 400,
                  ),
                ),
                if (widget.order.testMode) ...[
                  SizedBox(height: 18 * s),
                  _TestNote(scale: s),
                ],
              ] else
                SizedBox(
                  width: double.infinity,
                  child: RambaButton(
                    label: 'Back to checkout',
                    onTap: () => Navigator.of(context).pop(),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TestNote extends StatelessWidget {
  const _TestNote({required this.scale});

  final double scale;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14 * scale, vertical: 10 * scale),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4D6),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        'Demo mode: no real money is taken. '
        'Approval is simulated in about 8 seconds. '
        'Use a phone ending in 0 to see a declined payment.',
        textAlign: TextAlign.center,
        style: rambaText(
          size: 12 * scale,
          color: const Color(0xFF6B4E00),
          weight: 600,
          height: 1.35,
        ),
      ),
    );
  }
}
