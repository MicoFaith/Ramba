import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/products.dart';
import '../navigation/ramba_route.dart';
import '../state/app_nav.dart';
import '../theme/ramba_theme.dart';
import '../utils/format.dart';
import 'home_widgets.dart' show glassColor;
import 'product_media.dart';
import '../screens/search_results_screen.dart';
import '../screens/sell_screen.dart';

/// Full-bleed hero: brand story over a real product photo when one exists.
class StoreHero extends StatelessWidget {
  const StoreHero({
    super.key,
    required this.scale,
    required this.width,
    required this.product,
    required this.onShop,
  });

  final double scale;
  final double width;
  final Product? product;
  final VoidCallback onShop;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final height = (width * 0.78).clamp(280.0, 380.0);

    return Padding(
      padding: EdgeInsets.fromLTRB(14 * s, 10 * s, 14 * s, 0),
      child: Semantics(
        button: true,
        label: 'Reuse furniture that fits your home. Shop now',
        excludeSemantics: true,
        onTap: onShop,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(RambaSpace.radiusXl),
            onTap: onShop,
            child: Ink(
              height: height,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(RambaSpace.radiusXl),
                boxShadow: RambaSpace.cardShadow,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(RambaSpace.radiusXl),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (product != null)
                      ProductMedia(
                        product: product!,
                        scale: s * 1.1,
                        playVideo: true,
                        drift: true,
                        alignment: const Alignment(0, 0.1),
                      )
                    else
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              RambaColors.brandGreenMid,
                              RambaColors.brandGreenDeep,
                            ],
                          ),
                        ),
                      ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: [0.15, 1],
                          colors: [Color(0x22000000), Color(0xCC0B4A28)],
                        ),
                      ),
                    ),
                    Padding(
                      padding:
                          EdgeInsets.fromLTRB(18 * s, 18 * s, 18 * s, 18 * s),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 10 * s,
                              vertical: 5 * s,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(
                                RambaSpace.radiusSm,
                              ),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Text(
                              'Ramba marketplace',
                              style: rambaText(
                                size: 11 * s,
                                color: Colors.white,
                                weight: 600,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ),
                          const Spacer(flex: 2),
                          Flexible(
                            flex: 5,
                            child: Align(
                              alignment: Alignment.bottomLeft,
                              child: SingleChildScrollView(
                                physics: const NeverScrollableScrollPhysics(),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Furniture worth keeping in use',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: rambaText(
                                        size: 26 * s,
                                        color: Colors.white,
                                        weight: 800,
                                        height: 1.12,
                                        letterSpacing: -0.5,
                                      ),
                                    ),
                                    SizedBox(height: 6 * s),
                                    Text(
                                      'Buy, rent or give away quality pieces. '
                                      'Ramba holds payment until delivery.',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: rambaText(
                                        size: 12.5 * s,
                                        color: Colors.white
                                            .withValues(alpha: 0.92),
                                        weight: 400,
                                        height: 1.3,
                                      ),
                                    ),
                                    SizedBox(height: 14 * s),
                                    Wrap(
                                      spacing: 10 * s,
                                      runSpacing: 8 * s,
                                      children: [
                                        _HeroCta(
                                          label: 'Shop now',
                                          filled: true,
                                          scale: s,
                                          onTap: onShop,
                                        ),
                                        _HeroCta(
                                          label: 'Sell an item',
                                          filled: false,
                                          scale: s,
                                          onTap: () =>
                                              Navigator.of(context).push(
                                            rambaRoute<void>(
                                              const SellScreen(),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroCta extends StatelessWidget {
  const _HeroCta({
    required this.label,
    required this.filled,
    required this.scale,
    required this.onTap,
  });

  final String label;
  final bool filled;
  final double scale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: filled ? Colors.white : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: 16 * scale,
            vertical: 11 * scale,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: filled
                ? null
                : Border.all(color: Colors.white.withValues(alpha: 0.7)),
          ),
          child: Text(
            label,
            style: rambaText(
              size: 13 * scale,
              color: filled ? RambaColors.greenText : Colors.white,
              weight: 700,
            ),
          ),
        ),
      ),
    );
  }
}

/// Two campaign cards: rent and free donations, driven by real catalogue counts.
class CampaignStrip extends StatelessWidget {
  const CampaignStrip({
    super.key,
    required this.scale,
    required this.rentCount,
    required this.freeCount,
    required this.onRent,
    required this.onFree,
  });

  final double scale;
  final int rentCount;
  final int freeCount;
  final VoidCallback onRent;
  final VoidCallback onFree;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Padding(
      padding: EdgeInsets.fromLTRB(14 * s, 16 * s, 14 * s, 0),
      child: Row(
        children: [
          Expanded(
            child: _CampaignCard(
              scale: s,
              title: 'Rent for events',
              subtitle: rentCount == 0
                  ? 'Chairs, tents and more'
                  : '$rentCount items ready today',
              icon: Icons.event_available_outlined,
              colors: const [Color(0xFFC9A46C), Color(0xFF8A6330)],
              onTap: onRent,
            ),
          ),
          SizedBox(width: 10 * s),
          Expanded(
            child: _CampaignCard(
              scale: s,
              title: 'Free for orgs',
              subtitle: freeCount == 0
                  ? 'Schools and charities'
                  : '$freeCount donations waiting',
              icon: Icons.volunteer_activism_outlined,
              colors: const [Color(0xFF4F9B78), Color(0xFF245F46)],
              onTap: onFree,
            ),
          ),
        ],
      ),
    );
  }
}

class _CampaignCard extends StatelessWidget {
  const _CampaignCard({
    required this.scale,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.colors,
    required this.onTap,
  });

  final double scale;
  final String title;
  final String subtitle;
  final IconData icon;
  final List<Color> colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Semantics(
      button: true,
      label: '$title. $subtitle',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(RambaSpace.radiusLg),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Ink(
            padding: EdgeInsets.all(14 * s),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(RambaSpace.radiusLg),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: colors,
              ),
              boxShadow: [
                BoxShadow(
                  color: colors.last.withValues(alpha: 0.28),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: 90 * s),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(icon, color: Colors.white, size: 22 * s),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: rambaText(
                          size: 14.5 * s,
                          color: Colors.white,
                          weight: 700,
                        ),
                      ),
                      SizedBox(height: 2 * s),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: rambaText(
                          size: 11.4 * s,
                          color: Colors.white.withValues(alpha: 0.9),
                          weight: 400,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Visual category mosaic: larger tiles than the chip row.
class CategoryMosaic extends StatelessWidget {
  const CategoryMosaic({super.key, required this.scale});

  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final tiles = ProductCategory.values;
    return Padding(
      padding: EdgeInsets.fromLTRB(14 * s, 8 * s, 14 * s, 0),
      child: Column(
        children: [
          Row(
            children: [
              for (var i = 0; i < 3 && i < tiles.length; i++) ...[
                if (i > 0) SizedBox(width: 10 * s),
                Expanded(
                  child: _CategoryCell(category: tiles[i], scale: s),
                ),
              ],
            ],
          ),
          if (tiles.length > 3) ...[
            SizedBox(height: 10 * s),
            Row(
              children: [
                for (var i = 3; i < tiles.length; i++) ...[
                  if (i > 3) SizedBox(width: 10 * s),
                  Expanded(
                    child: _CategoryCell(category: tiles[i], scale: s),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _CategoryCell extends StatelessWidget {
  const _CategoryCell({
    required this.category,
    required this.scale,
  });

  final ProductCategory category;
  final double scale;

  Color get _wash => switch (category) {
        ProductCategory.livingRoom => RambaColors.sand,
        ProductCategory.bedroom => RambaColors.mint,
        ProductCategory.dining => const Color(0xFFF0E0D2),
        ProductCategory.storage => RambaColors.skySage,
        ProductCategory.equipment => const Color(0xFFE2EEE7),
      };

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final count = catalog.where((p) => p.category == category).length;
    return Semantics(
      button: true,
      label: '${category.label}, $count items',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(RambaSpace.radiusLg),
          onTap: () {
            HapticFeedback.selectionClick();
            Navigator.of(context).push(
              rambaRoute<void>(
                SearchResultsScreen(initialCategory: category),
              ),
            );
          },
          child: Ink(
            padding: EdgeInsets.all(12 * s),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(RambaSpace.radiusLg),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_wash, RambaColors.cardFill],
              ),
              border: Border.all(color: RambaColors.cardBorder),
              boxShadow: RambaSpace.softShadow,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: 78 * s),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 36 * s,
                    height: 36 * s,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      category.icon,
                      size: 20 * s,
                      color: RambaColors.greenText,
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        category.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: rambaText(
                          size: 13 * s,
                          color: RambaColors.strongText,
                          weight: 700,
                        ),
                      ),
                      Text(
                        count == 1 ? '1 item' : '$count items',
                        style: rambaText(
                          size: 11 * s,
                          color: RambaColors.mutedText,
                          weight: 400,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Trust strip at the bottom of home / account.
class TrustFooter extends StatelessWidget {
  const TrustFooter({super.key, required this.scale});

  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final items = const [
      (Icons.verified_user_outlined, 'Pay safely', 'Money held until delivery'),
      (Icons.local_shipping_outlined, 'Local delivery', 'Across Rwanda'),
      (Icons.recycling_outlined, 'Reuse first', 'Buy, rent or donate'),
    ];
    return Padding(
      padding: EdgeInsets.fromLTRB(14 * s, 22 * s, 14 * s, 8 * s),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 10 * s, vertical: 16 * s),
        decoration: BoxDecoration(
          color: glassColor(0.92),
          borderRadius: BorderRadius.circular(RambaSpace.radiusLg),
          border: Border.all(color: RambaColors.cardBorder),
        ),
        child: Row(
          children: [
            for (final (icon, title, body) in items)
              Expanded(
                child: Column(
                  children: [
                    Container(
                      width: 40 * s,
                      height: 40 * s,
                      decoration: const BoxDecoration(
                        color: RambaColors.brandGreenSoft,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, size: 20 * s, color: RambaColors.greenText),
                    ),
                    SizedBox(height: 8 * s),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: rambaText(
                        size: 12 * s,
                        color: RambaColors.strongText,
                        weight: 700,
                      ),
                    ),
                    SizedBox(height: 2 * s),
                    Text(
                      body,
                      textAlign: TextAlign.center,
                      style: rambaText(
                        size: 10.5 * s,
                        color: RambaColors.mutedText,
                        weight: 400,
                        height: 1.25,
                      ),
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

/// Numbered checkout progress: Order → Delivery → Pay.
class CheckoutSteps extends StatelessWidget {
  const CheckoutSteps({
    super.key,
    required this.scale,
    required this.current,
  });

  final double scale;

  /// 1-based step.
  final int current;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final steps = const ['Order', 'Delivery', 'Pay'];
    return Padding(
      padding: EdgeInsets.only(bottom: 16 * s),
      child: Row(
        children: [
          for (var i = 0; i < steps.length; i++) ...[
            if (i > 0)
              Expanded(
                child: Container(
                  height: 2,
                  margin: EdgeInsets.symmetric(horizontal: 6 * s),
                  color: i < current
                      ? RambaColors.brandGreen
                      : RambaColors.divider,
                ),
              ),
            Column(
              children: [
                Container(
                  width: 28 * s,
                  height: 28 * s,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i + 1 <= current
                        ? RambaColors.brandGreen
                        : RambaColors.surfaceRaised,
                    border: Border.all(
                      color: i + 1 <= current
                          ? RambaColors.brandGreen
                          : RambaColors.cardBorder,
                    ),
                  ),
                  child: Text(
                    '${i + 1}',
                    style: rambaText(
                      size: 12 * s,
                      color: i + 1 <= current
                          ? Colors.white
                          : RambaColors.mutedText,
                      weight: 700,
                    ),
                  ),
                ),
                SizedBox(height: 4 * s),
                Text(
                  steps[i],
                  style: rambaText(
                    size: 11 * s,
                    color: i + 1 <= current
                        ? RambaColors.strongText
                        : RambaColors.mutedText,
                    weight: i + 1 == current ? 700 : 500,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Compact price + stock line for product pages.
class PriceBlock extends StatelessWidget {
  const PriceBlock({
    super.key,
    required this.product,
    required this.scale,
  });

  final Product product;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          product.isDonation ? 'Free' : product.priceLabel,
          style: rambaText(
            size: 28 * s,
            color: RambaColors.greenText,
            weight: 800,
            letterSpacing: -0.5,
          ),
        ),
        if (product.canRent)
          Text(
            '+ ${formatFrw(product.depositFrw)} deposit, returned when you bring it back',
            style: rambaText(
              size: 12.6 * s,
              color: RambaColors.mutedText,
              weight: 500,
            ),
          )
        else if (product.isDonation)
          Text(
            'A donation for registered organisations',
            style: rambaText(
              size: 12.6 * s,
              color: RambaColors.mutedText,
              weight: 500,
            ),
          ),
        SizedBox(height: 8 * s),
        Container(
          padding: EdgeInsets.symmetric(horizontal: 10 * s, vertical: 5 * s),
          decoration: BoxDecoration(
            color: product.available
                ? RambaColors.brandGreenSoft
                : const Color(0xFFF8E8E5),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            product.available
                ? (product.isDonation
                    ? 'Available to claim'
                    : product.canRent
                        ? 'Available to rent'
                        : 'In stock')
                : 'Not available',
            style: rambaText(
              size: 11.5 * s,
              color: product.available
                  ? RambaColors.greenText
                  : RambaColors.error,
              weight: 700,
            ),
          ),
        ),
      ],
    );
  }
}

/// Opens the home tab and clears any pushed routes.
void goShopHome(BuildContext context) {
  Navigator.of(context).popUntil((route) => route.isFirst);
  AppTabs.current.value = AppTabs.home;
}
