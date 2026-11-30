import 'package:material_ui/material_ui.dart';

import '../data/products.dart';
import '../data/video_library.dart';
import '../navigation/ramba_route.dart';
import '../services/market_service.dart';
import '../state/cart.dart';
import '../state/recent.dart';
import '../theme/ramba_theme.dart';
import '../utils/format.dart';
import '../utils/layout.dart';
import '../widgets/auth_widgets.dart' show AuthMetrics;
import '../widgets/home_widgets.dart';
import '../widgets/liquid_background.dart';
import '../widgets/product_grid.dart';
import '../widgets/product_media.dart';
import '../widgets/product_widgets.dart';
import '../widgets/ramba_button.dart';
import '../widgets/shop_page.dart';
import 'checkout_screen.dart';
import 'claim_screen.dart';

/// The full page for one product: big picture or video, price, description,
/// how many to buy, and the "Add to cart" and "Buy now" buttons.
class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({super.key, required this.product});

  final Product product;

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  int _quantity = 1;
  int _days = 1;
  bool get _renting => product.canRent;

  Product get product => widget.product;

  ReviewList _reviews = const ReviewList();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) recentlyViewed.add(product.id);
    });
    _loadReviews();
  }

  Future<void> _loadReviews() async {
    if (product.isDonation) return;
    final found = await marketService.fetchReviews(product.id);
    if (mounted) setState(() => _reviews = found);
  }

  void _rentNow() {
    Navigator.of(context).push(
      rambaRoute<void>(CheckoutScreen(rent: RentRequest(product, _days))),
    );
  }

  void _claim() {
    Navigator.of(context).push(rambaRoute<void>(ClaimScreen(product: product)));
  }

  /// The buttons at the bottom: what can be done with this item.
  Widget _actions() {
    if (product.isMine) {
      return const _Note('This is your item. Manage it from Sell on Ramba.');
    }
    if (!product.available) {
      return const _Note('This item is not available right now.');
    }
    if (product.isDonation) {
      return RambaButton(
        label: 'Claim this donation',
        icon: Icons.volunteer_activism_outlined,
        onTap: _claim,
      );
    }
    if (_renting) {
      return RambaButton(
        label: 'Rent now \u00B7 ${formatFrw(_days * product.rentPerDayFrw + product.depositFrw)}',
        icon: Icons.event_available_outlined,
        onTap: _rentNow,
      );
    }
    return Row(
      children: [
        Expanded(
          child: RambaButton(
            label: 'Add to cart',
            icon: Icons.add_shopping_cart_rounded,
            secondary: true,
            onTap: _addToCart,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: RambaButton(label: 'Buy now', onTap: _buyNow),
        ),
      ],
    );
  }

  void _addToCart() {
    cart.add(product, quantity: _quantity);
    showAddedToCart(context, product);
  }

  void _buyNow() {
    cart.add(product, quantity: _quantity);
    Navigator.of(context).push(rambaRoute<void>(const CheckoutScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final total = product.priceFrw * _quantity;
    final related = catalog
        .where((p) => p.category == product.category && p.id != product.id)
        .toList();
    final more = related.isEmpty
        ? catalog.where((p) => p.id != product.id).take(5).toList()
        : related;

    return Scaffold(
      backgroundColor: RambaColors.authBackground,
      body: LiquidBackground(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AuthMetrics.maxWidth),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final s = shopScale(width);
                final hasVideo = VideoLibrary.pathFor(product.id) != null;

                return Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Stack(
                              children: [
                                SizedBox(
                                  height: width * 1.02,
                                  width: width,
                                  child: ExcludeSemantics(
                                    child: ProductMedia(
                                      product: product,
                                      scale: s * 1.3,
                                      playVideo: true,
                                      drift: true,
                                      alignment: const Alignment(0, 0.3),
                                    ),
                                  ),
                                ),
                                SafeArea(
                                  child: Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      8 * s,
                                      6 * s,
                                      8 * s,
                                      0,
                                    ),
                                    child: Row(
                                      children: [
                                        RoundBackButton(scale: s),
                                        const Spacer(),
                                        _FavoriteCircle(
                                          product: product,
                                          scale: s,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (hasVideo)
                                  Positioned(
                                    left: 16 * s,
                                    bottom: 40 * s,
                                    child: const ProductTag(
                                      text: 'Video',
                                      scale: 1.1,
                                    ),
                                  ),
                              ],
                            ),
                            Transform.translate(
                              offset: Offset(0, -26 * s),
                              child: Container(
                                width: width,
                                padding: EdgeInsets.fromLTRB(
                                  18 * s,
                                  20 * s,
                                  18 * s,
                                  0,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xF2F6F8F4),
                                  borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(28 * s),
                                  ),
                                ),
                                child: _details(s, total),
                              ),
                            ),
                            Transform.translate(
                              offset: Offset(0, -26 * s),
                              child: Container(
                                color: const Color(0xF2F6F8F4),
                                padding: EdgeInsets.only(bottom: 20 * s),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SectionHeader(
                                      scale: s,
                                      title: 'You may also like',
                                      edge: 18,
                                    ),
                                    ProductRow(
                                      products: more,
                                      scale: s,
                                      width: width,
                                      edge: 18,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    BottomBar(
                      child: SafeArea(
                        top: false,
                        child: _actions(),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _details(double s, int total) {
    final deliveredBy = product.deliveryByRamba ? 'Ramba' : 'the seller';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8 * s,
          runSpacing: 6 * s,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _Pill(text: product.category.label, scale: s),
            _Pill(text: conditionLabel(product.condition), scale: s),
            if (product.badge != null)
              ProductTag(text: product.badge!, scale: s * 1.1),
          ],
        ),
        SizedBox(height: 12 * s),
        Semantics(
          header: true,
          child: Text(
            product.name,
            style: rambaText(
              size: 24 * s,
              color: RambaColors.strongText,
              weight: 700,
              letterSpacing: -0.4,
              height: 1.2,
            ),
          ),
        ),
        SizedBox(height: 4 * s),
        Text(
          product.type,
          style: rambaText(
            size: 13.5 * s,
            color: RambaColors.mutedText,
            weight: 400,
          ),
        ),
        if (product.reviews > 0) ...[
          SizedBox(height: 10 * s),
          RatingLine(product: product, scale: s * 1.15),
        ],
        SizedBox(height: 14 * s),
        if (product.isDonation) ...[
          Text(
            'Free',
            style: rambaText(
              size: 26 * s,
              color: RambaColors.greenText,
              weight: 800,
              letterSpacing: -0.4,
            ),
          ),
          Text(
            'A donation for registered organisations',
            style: rambaText(
              size: 12.6 * s,
              color: RambaColors.mutedText,
              weight: 500,
            ),
          ),
        ] else ...[
          Text(
            product.priceLabel,
            style: rambaText(
              size: 26 * s,
              color: RambaColors.greenText,
              weight: 800,
              letterSpacing: -0.4,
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
            ),
        ],
        SizedBox(height: 14 * s),
        Text(
          product.description,
          style: rambaText(
            size: 14 * s,
            color: const Color(0xFF3A3A3A),
            weight: 400,
            height: 1.5,
          ),
        ),
        SizedBox(height: 18 * s),
        if (!product.isDonation && !product.isMine && _renting)
          GlassCard(
            padding: EdgeInsets.all(14 * s),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'How many days?',
                            style: rambaText(
                              size: 13.5 * s,
                              color: RambaColors.strongText,
                              weight: 600,
                            ),
                          ),
                          Text(
                            '${formatFrw(product.rentPerDayFrw)} a day',
                            style: rambaText(
                              size: 12 * s,
                              color: RambaColors.mutedText,
                              weight: 400,
                            ),
                          ),
                        ],
                      ),
                    ),
                    QuantityStepper(
                      quantity: _days,
                      max: 60,
                      productName: 'rental days',
                      onChanged: (value) => setState(() => _days = value),
                    ),
                  ],
                ),
                Divider(height: 20 * s, color: RambaColors.divider),
                _MoneyLine(
                  label: 'Rent for $_days ${_days == 1 ? 'day' : 'days'}',
                  value: formatFrw(_days * product.rentPerDayFrw),
                  scale: s,
                ),
                SizedBox(height: 6 * s),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Deposit (you get it back)',
                        style: rambaText(
                          size: 12.8 * s,
                          color: RambaColors.mutedText,
                          weight: 400,
                        ),
                      ),
                    ),
                    Text(
                      formatFrw(product.depositFrw),
                      style: rambaText(
                        size: 13 * s,
                        color: RambaColors.strongText,
                        weight: 600,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 6 * s),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'You pay today',
                        style: rambaText(
                          size: 13.5 * s,
                          color: RambaColors.strongText,
                          weight: 700,
                        ),
                      ),
                    ),
                    Text(
                      formatFrw(
                        _days * product.rentPerDayFrw + product.depositFrw,
                      ),
                      style: rambaText(
                        size: 14.5 * s,
                        color: RambaColors.greenText,
                        weight: 800,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          )
        else if (product.canBuy && !product.isMine)
          GlassCard(
            padding: EdgeInsets.symmetric(horizontal: 14 * s, vertical: 10 * s),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Quantity',
                        style: rambaText(
                          size: 13.5 * s,
                          color: RambaColors.strongText,
                          weight: 600,
                        ),
                      ),
                      Text(
                        'Total ${formatFrw(total)}',
                        style: rambaText(
                          size: 12 * s,
                          color: RambaColors.mutedText,
                          weight: 400,
                        ),
                      ),
                    ],
                  ),
                ),
                QuantityStepper(
                  quantity: _quantity,
                  productName: product.name,
                  onChanged: (value) => setState(() => _quantity = value),
                ),
              ],
            ),
          ),
        SizedBox(height: 12 * s),
        _InfoCard(
          icon: Icons.storefront_outlined,
          scale: s,
          title: product.isDonation
              ? 'Given by ${product.sellerName}'
              : product.canRent
                  ? 'Rented out by ${product.sellerName}'
                  : 'Sold by ${product.sellerName}',
          text: '${product.district}. Delivered by $deliveredBy.',
        ),
        SizedBox(height: 12 * s),
        _InfoCard(
          icon: product.isDonation
              ? Icons.volunteer_activism_outlined
              : Icons.verified_user_outlined,
          scale: s,
          title: product.isDonation ? 'For organisations' : 'Pay safely',
          text: product.isDonation
              ? 'Schools, churches, charities and other registered '
                  'organisations can claim this for free.'
              : _renting
                  ? 'Ramba holds your payment. Your deposit comes back when '
                      'the item is returned.'
                  : 'Ramba holds your payment until you confirm you received '
                      'the item. If it does not arrive, you get your money back.',
        ),
        if (!product.isDonation) ...[
          SizedBox(height: 12 * s),
          _InfoCard(
            icon: Icons.local_shipping_outlined,
            scale: s,
            title: _renting ? 'Delivery and return' : 'Delivery',
            text: '${deliveryEstimate(product.district)} '
                '${_renting ? 'Hand it back on the last day.' : 'You can cancel before it ships.'}',
          ),
        ],
        if (!product.isDonation) ...[
          SizedBox(height: 22 * s),
          _ReviewsSection(reviews: _reviews, scale: s),
        ],
        SizedBox(height: 22 * s),
      ],
    );
  }
}

/// A rough guide to how long delivery takes, by the item's district.
String deliveryEstimate(String district) {
  const kigali = ['kigali', 'gasabo', 'kicukiro', 'nyarugenge'];
  final inKigali = kigali.any(district.toLowerCase().contains);
  return inKigali
      ? 'Estimated 1\u20132 days in Kigali.'
      : 'Estimated 2\u20134 days from $district.';
}

class _MoneyLine extends StatelessWidget {
  const _MoneyLine({
    required this.label,
    required this.value,
    required this.scale,
  });

  final String label;
  final String value;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: rambaText(
              size: 12.8 * scale,
              color: RambaColors.mutedText,
              weight: 400,
            ),
          ),
        ),
        Text(
          value,
          style: rambaText(
            size: 13 * scale,
            color: RambaColors.strongText,
            weight: 600,
          ),
        ),
      ],
    );
  }
}

/// Stars, an average and what people who really received the item wrote.
class _ReviewsSection extends StatelessWidget {
  const _ReviewsSection({required this.reviews, required this.scale});

  final ReviewList reviews;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Reviews',
            style: rambaText(
              size: 17 * s,
              color: RambaColors.strongText,
              weight: 700,
            ),
          ),
        ),
        SizedBox(height: 8 * s),
        if (reviews.count == 0)
          Text(
            'No reviews yet. People who receive this item can rate it.',
            style: rambaText(
              size: 12.6 * s,
              color: RambaColors.mutedText,
              weight: 400,
              height: 1.4,
            ),
          )
        else ...[
          Row(
            children: [
              Text(
                reviews.average.toStringAsFixed(1),
                style: rambaText(
                  size: 30 * s,
                  color: RambaColors.strongText,
                  weight: 800,
                ),
              ),
              SizedBox(width: 10 * s),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stars(rating: reviews.average, size: 16 * s),
                  Text(
                    '${reviews.count} ${reviews.count == 1 ? 'review' : 'reviews'} '
                    'from real buyers',
                    style: rambaText(
                      size: 11.8 * s,
                      color: RambaColors.mutedText,
                      weight: 400,
                    ),
                  ),
                ],
              ),
            ],
          ),
          SizedBox(height: 10 * s),
          for (final review in reviews.reviews.take(5)) ...[
            GlassCard(
              padding: EdgeInsets.all(12 * s),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          review.name,
                          style: rambaText(
                            size: 13 * s,
                            color: RambaColors.strongText,
                            weight: 600,
                          ),
                        ),
                      ),
                      Stars(rating: review.rating.toDouble(), size: 13 * s),
                    ],
                  ),
                  if (review.comment.isNotEmpty) ...[
                    SizedBox(height: 4 * s),
                    Text(
                      review.comment,
                      style: rambaText(
                        size: 12.6 * s,
                        color: const Color(0xFF3A3A3A),
                        weight: 400,
                        height: 1.4,
                      ),
                    ),
                  ],
                  SizedBox(height: 6 * s),
                  Row(
                    children: [
                      Icon(
                        Icons.verified_rounded,
                        size: 13 * s,
                        color: RambaColors.greenText,
                      ),
                      SizedBox(width: 4 * s),
                      Text(
                        'Verified purchase',
                        style: rambaText(
                          size: 11 * s,
                          color: RambaColors.greenText,
                          weight: 600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            SizedBox(height: 8 * s),
          ],
        ],
      ],
    );
  }
}

/// Five stars filled to match a rating.
class Stars extends StatelessWidget {
  const Stars({super.key, required this.rating, this.size = 16});

  final double rating;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            rating >= i - 0.25
                ? Icons.star_rounded
                : rating >= i - 0.75
                    ? Icons.star_half_rounded
                    : Icons.star_outline_rounded,
            size: size,
            color: const Color(0xFFF2A81D),
          ),
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.title,
    required this.text,
    required this.scale,
  });

  final IconData icon;
  final String title;
  final String text;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return GlassCard(
      padding: EdgeInsets.all(14 * s),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22 * s, color: RambaColors.greenText),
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
                SizedBox(height: 2 * s),
                Text(
                  text,
                  style: rambaText(
                    size: 12.6 * s,
                    color: const Color(0xFF2E3A2F),
                    weight: 400,
                    height: 1.35,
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

/// A calm message in place of the buy buttons.
class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: rambaText(
          size: 13.5,
          color: RambaColors.mutedText,
          weight: 600,
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.scale});

  final String text;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10 * scale, vertical: 4 * scale),
      decoration: BoxDecoration(
        color: RambaColors.greenTint,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: rambaText(
          size: 11 * scale,
          color: RambaColors.greenText,
          weight: 600,
        ),
      ),
    );
  }
}

/// A larger heart that sits over the picture on the product page.
class _FavoriteCircle extends StatelessWidget {
  const _FavoriteCircle({required this.product, required this.scale});

  final Product product;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 2),
      child: FavoriteButton(product: product, scale: scale, diameter: 38),
    );
  }
}
