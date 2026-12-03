import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/ramba_theme.dart';
import '../utils/layout.dart';
import 'auth_widgets.dart' show AuthMetrics;
import 'home_widgets.dart';
import 'liquid_background.dart';

/// A page with the soft moving background, a back button, a title and room
/// for a pinned bar at the bottom.
class ShopPage extends StatelessWidget {
  const ShopPage({
    super.key,
    required this.title,
    required this.builder,
    this.trailing,
    this.bottom,
  });

  final String title;

  /// Builds the page body. Receives the screen scale and the usable width.
  final Widget Function(BuildContext context, double scale, double width)
      builder;
  final Widget? trailing;

  /// A bar pinned under the body, for example a "Checkout" button.
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
                  return Column(
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(8 * s, 6 * s, 14 * s, 4 * s),
                        child: Row(
                          children: [
                            RoundBackButton(scale: s),
                            SizedBox(width: 4 * s),
                            Expanded(
                              child: Semantics(
                                header: true,
                                child: Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: rambaText(
                                    size: 20 * s,
                                    color: RambaColors.strongText,
                                    weight: 700,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                              ),
                            ),
                            ?trailing,
                          ],
                        ),
                      ),
                      Expanded(
                        child: builder(context, s, constraints.maxWidth),
                      ),
                      ?bottom,
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A round "back" button with a 48 x 48 tappable area.
class RoundBackButton extends StatelessWidget {
  const RoundBackButton({super.key, required this.scale, this.onTap});

  final double scale;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    void go() {
      HapticFeedback.selectionClick();
      (onTap ?? () => Navigator.of(context).maybePop())();
    }

    return Tooltip(
      message: 'Back',
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: 'Back',
        excludeSemantics: true,
        onTap: go,
        child: InkResponse(
          radius: 26,
          onTap: go,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: Container(
                width: 36 * s.clamp(1.0, 1.2),
                height: 36 * s.clamp(1.0, 1.2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: glassColor(0.85),
                  border: Border.all(color: Colors.white),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x14000000),
                      blurRadius: 8,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.arrow_back_rounded,
                  size: 20 * s.clamp(1.0, 1.2),
                  color: RambaColors.strongText,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A frosted bar for the bottom of a page, with room for the home indicator.
class BottomBar extends StatelessWidget {
  const BottomBar({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: glassColor(0.85),
        border: const Border(top: BorderSide(color: Color(0xCCFFFFFF))),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 16,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// A frosted white card used for groups of information.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.radius = 20,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: glassColor(0.92),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: RambaColors.cardBorder.withValues(alpha: 0.85)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// A "- 1 +" control for choosing how many. Each button is 44 x 44.
class QuantityStepper extends StatelessWidget {
  const QuantityStepper({
    super.key,
    required this.quantity,
    required this.onChanged,
    this.min = 1,
    this.max = 9,
    this.productName = 'item',
  });

  final int quantity;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;
  final String productName;

  @override
  Widget build(BuildContext context) {
    Widget button({
      required IconData icon,
      required String label,
      required bool enabled,
      required VoidCallback onTap,
    }) {
      return Semantics(
        button: true,
        enabled: enabled,
        label: label,
        excludeSemantics: true,
        onTap: enabled ? onTap : null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled
              ? () {
                  HapticFeedback.selectionClick();
                  onTap();
                }
              : null,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(
              icon,
              size: 20,
              color: enabled
                  ? RambaColors.greenText
                  : RambaColors.greenText.withValues(alpha: 0.3),
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: RambaColors.greenTintBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          button(
            icon: quantity <= min && min == 0
                ? Icons.delete_outline_rounded
                : Icons.remove_rounded,
            label: quantity <= min && min == 0
                ? 'Remove $productName'
                : 'One less $productName',
            enabled: quantity > min || min == 0,
            onTap: () => onChanged(quantity - 1),
          ),
          Semantics(
            label: 'Quantity $quantity',
            excludeSemantics: true,
            child: SizedBox(
              width: 26,
              child: Text(
                '$quantity',
                textAlign: TextAlign.center,
                style: rambaText(
                  size: 15,
                  color: RambaColors.strongText,
                  weight: 700,
                ),
              ),
            ),
          ),
          button(
            icon: Icons.add_rounded,
            label: 'One more $productName',
            enabled: quantity < max,
            onTap: () => onChanged(quantity + 1),
          ),
        ],
      ),
    );
  }
}
