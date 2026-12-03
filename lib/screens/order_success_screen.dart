import 'package:material_ui/material_ui.dart';

import '../navigation/ramba_route.dart';
import '../state/app_nav.dart';
import '../theme/ramba_theme.dart';
import '../utils/format.dart';
import '../utils/layout.dart';
import '../widgets/auth_widgets.dart' show AuthMetrics;
import '../widgets/liquid_background.dart';
import '../widgets/ramba_button.dart';
import '../widgets/shop_page.dart';
import '../widgets/success_check.dart';
import 'checkout_screen.dart' show PaymentMethod;
import 'orders_screen.dart';

/// Shown after an order is placed.
class OrderSuccessScreen extends StatelessWidget {
  const OrderSuccessScreen({
    super.key,
    required this.orderId,
    required this.total,
    required this.itemCount,
    required this.method,
    this.testMode = false,
    this.renting = false,
  });

  /// True for a rental, which also holds a refundable deposit.
  final bool renting;

  final String orderId;
  final int total;
  final int itemCount;
  final PaymentMethod method;

  /// True when the server is in test mode, so no real money was taken.
  final bool testMode;

  @override
  Widget build(BuildContext context) {
    // Back goes to the home screen, never back into a finished checkout.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) openHomeTab(context);
      },
      child: Scaffold(
        backgroundColor: RambaColors.authBackground,
        body: LiquidBackground(
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints:
                    const BoxConstraints(maxWidth: AuthMetrics.maxWidth),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final s = shopScale(constraints.maxWidth);
                    return Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20 * s),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SuccessCheck(size: 104 * s),
                          SizedBox(height: 26 * s),
                          Semantics(
                            header: true,
                            child: Text(
                              'Order placed',
                              style: rambaText(
                                size: 26 * s,
                                color: RambaColors.strongText,
                                weight: 800,
                                letterSpacing: -0.5,
                              ),
                            ),
                          ),
                          SizedBox(height: 8 * s),
                          Text(
                            renting
                                ? 'Thank you! The owner has been told. Ramba holds your payment and returns the deposit when the item is back.'
                                : 'Thank you! The seller has been told. Ramba holds your payment until you confirm you received your order.',
                            textAlign: TextAlign.center,
                            style: rambaText(
                              size: 14 * s,
                              color: RambaColors.mutedText,
                              weight: 400,
                              height: 1.45,
                            ),
                          ),
                          SizedBox(height: 22 * s),
                          GlassCard(
                            padding: EdgeInsets.all(16 * s),
                            child: Column(
                              children: [
                                _Line('Order number', orderId, s, bold: true),
                                _Line(
                                  'Items',
                                  '$itemCount',
                                  s,
                                ),
                                _Line('Payment', method.title, s),
                                Divider(height: 18 * s, color: RambaColors.divider),
                                _Line('Total', formatFrw(total), s, bold: true),
                              ],
                            ),
                          ),
                          if (testMode) ...[
                            SizedBox(height: 12 * s),
                            Text(
                              'Demo mode: no real money was taken. '
                              'Open My orders → confirm “I received it” to finish the flow and leave a review.',
                              textAlign: TextAlign.center,
                              style: rambaText(
                                size: 12 * s,
                                color: const Color(0xFF6B4E00),
                                weight: 600,
                                height: 1.35,
                              ),
                            ),
                          ],
                          SizedBox(height: 24 * s),
                          RambaButton(
                            label: 'View my orders',
                            secondary: true,
                            onTap: () {
                              Navigator.of(context)
                                  .popUntil((route) => route.isFirst);
                              AppTabs.current.value = AppTabs.home;
                              Navigator.of(context).push(
                                rambaRoute<void>(const OrdersScreen()),
                              );
                            },
                          ),
                          SizedBox(height: 10 * s),
                          RambaButton(
                            label: 'Continue shopping',
                            onTap: () => openHomeTab(context),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, this.scale, {this.bold = false});

  final String label;
  final String value;
  final double scale;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4 * s),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: rambaText(
                size: 13 * s,
                color: RambaColors.mutedText,
                weight: 400,
              ),
            ),
          ),
          Text(
            value,
            style: rambaText(
              size: 14 * s,
              color: bold ? RambaColors.greenText : RambaColors.strongText,
              weight: bold ? 800 : 600,
            ),
          ),
        ],
      ),
    );
  }
}
