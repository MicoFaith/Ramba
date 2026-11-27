import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../navigation/ramba_route.dart';
import '../state/app_nav.dart';
import '../state/cart.dart';
import '../theme/ramba_theme.dart';
import '../utils/format.dart';
import '../utils/layout.dart';
import '../widgets/product_grid.dart' show FadeUp;
import '../widgets/product_widgets.dart';
import '../widgets/ramba_button.dart';
import '../widgets/shop_page.dart';
import '../widgets/tab_header.dart';
import 'checkout_screen.dart';

/// The Cart tab: what has been added, how many, the total, and the way to
/// check out and buy.
class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final s = shopScale(constraints.maxWidth);

        return SafeArea(
          bottom: false,
          child: ListenableBuilder(
            listenable: cart,
            builder: (context, _) {
              final lines = cart.lines;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TabHeader(
                    title: lines.isEmpty
                        ? 'Cart'
                        : 'Cart (${cart.itemCount})',
                    scale: s,
                  ),
                  Expanded(
                    child: lines.isEmpty
                        ? EmptyState(
                            scale: s,
                            icon: Icons.shopping_bag_outlined,
                            title: 'Your cart is empty',
                            message:
                                'Tap the + on any product to add it, then come back here to buy.',
                            child: SizedBox(
                              width: 210 * s,
                              child: RambaButton(
                                label: 'Start shopping',
                                onTap: () =>
                                    AppTabs.current.value = AppTabs.home,
                              ),
                            ),
                          )
                        : ListView(
                            physics: const BouncingScrollPhysics(),
                            padding: EdgeInsets.fromLTRB(
                              14 * s,
                              4 * s,
                              14 * s,
                              20 * s,
                            ),
                            children: [
                              for (final line in lines)
                                Padding(
                                  padding: EdgeInsets.only(bottom: 10 * s),
                                  child: _CartTile(line: line, scale: s),
                                ),
                              SizedBox(height: 4 * s),
                              FadeUp(child: OrderTotals(scale: s)),
                            ],
                          ),
                  ),
                  if (lines.isNotEmpty)
                    BottomBar(
                      child: Row(
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Total',
                                style: rambaText(
                                  size: 12,
                                  color: RambaColors.mutedText,
                                  weight: 500,
                                ),
                              ),
                              Text(
                                formatFrw(cart.subtotal),
                                style: rambaText(
                                  size: 18,
                                  color: RambaColors.strongText,
                                  weight: 800,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: RambaButton(
                              label: 'Checkout',
                              icon: Icons.lock_outline_rounded,
                              onTap: () => Navigator.of(context).push(
                                rambaRoute<void>(const CheckoutScreen()),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _CartTile extends StatelessWidget {
  const _CartTile({required this.line, required this.scale});

  final CartLine line;
  final double scale;

  void _remove(BuildContext context) {
    final quantity = line.quantity;
    final product = line.product;
    cart.remove(product);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          // Float above the Checkout bar instead of covering it.
          margin: cart.isEmpty
              ? null
              : const EdgeInsets.fromLTRB(16, 0, 16, 84),
          content: Text('${product.name} removed'),
          action: SnackBarAction(
            label: 'Undo',
            textColor: const Color(0xFF9FE0B1),
            onPressed: () => cart.setQuantity(product, quantity),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final product = line.product;

    return Dismissible(
      key: ValueKey(product.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) {
        HapticFeedback.mediumImpact();
        _remove(context);
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: EdgeInsets.only(right: 22 * s),
        decoration: BoxDecoration(
          color: RambaColors.error.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      child: GlassCard(
        padding: EdgeInsets.all(10 * s),
        child: Row(
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(14 * s),
              onTap: () => openProduct(context, product),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14 * s),
                child: SizedBox(
                  width: 82 * s,
                  height: 92 * s,
                  child: ProductImage(
                    product: product,
                    scale: s,
                    alignment: const Alignment(0, 0.3),
                  ),
                ),
              ),
            ),
            SizedBox(width: 12 * s),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          product.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: rambaText(
                            size: 14 * s,
                            color: RambaColors.strongText,
                            weight: 600,
                            height: 1.25,
                          ),
                        ),
                      ),
                      Tooltip(
                        message: 'Remove',
                        excludeFromSemantics: true,
                        child: Semantics(
                          button: true,
                          label: 'Remove ${product.name} from cart',
                          excludeSemantics: true,
                          onTap: () => _remove(context),
                          child: InkResponse(
                            radius: 22,
                            onTap: () => _remove(context),
                            child: const SizedBox(
                              width: 36,
                              height: 36,
                              child: Icon(
                                Icons.close_rounded,
                                size: 20,
                                color: RambaColors.mutedText,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      formatFrw(line.total),
                      style: rambaText(
                        size: 15 * s,
                        color: RambaColors.greenText,
                        weight: 700,
                      ),
                    ),
                  ),
                  Text(
                    '${formatFrw(product.priceFrw)} each',
                    style: rambaText(
                      size: 11.8 * s,
                      color: RambaColors.mutedText,
                      weight: 400,
                    ),
                  ),
                  SizedBox(height: 6 * s),
                  Row(
                    children: [
                      QuantityStepper(
                        quantity: line.quantity,
                        min: 0,
                        productName: product.name,
                        onChanged: (value) {
                          if (value <= 0) {
                            _remove(context);
                          } else {
                            cart.setQuantity(product, value);
                          }
                        },
                      ),
                    ],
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

/// Subtotal and total lines for the cart.
class OrderTotals extends StatelessWidget {
  const OrderTotals({super.key, required this.scale});

  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    Widget row(String label, String value, {bool bold = false}) => Padding(
          padding: EdgeInsets.symmetric(vertical: 4 * s),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: rambaText(
                    size: (bold ? 15 : 13) * s,
                    color: bold ? RambaColors.strongText : RambaColors.mutedText,
                    weight: bold ? 700 : 400,
                  ),
                ),
              ),
              Text(
                value,
                style: rambaText(
                  size: (bold ? 16 : 13) * s,
                  color: bold ? RambaColors.greenText : RambaColors.strongText,
                  weight: bold ? 800 : 500,
                ),
              ),
            ],
          ),
        );

    return GlassCard(
      padding: EdgeInsets.symmetric(horizontal: 16 * s, vertical: 12 * s),
      child: ListenableBuilder(
        listenable: cart,
        builder: (context, _) => Column(
          children: [
            row(
              'Subtotal (${cart.itemCount} ${cart.itemCount == 1 ? 'item' : 'items'})',
              formatFrw(cart.subtotal),
            ),
            row('Delivery', 'Confirmed after you order'),
            Divider(height: 14 * s, color: RambaColors.divider),
            row('Total', formatFrw(cart.subtotal), bold: true),
          ],
        ),
      ),
    );
  }
}
