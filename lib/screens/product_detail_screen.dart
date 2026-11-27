import 'package:material_ui/material_ui.dart';

import '../data/products.dart';
import '../data/video_library.dart';
import '../navigation/ramba_route.dart';
import '../state/cart.dart';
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

  Product get product => widget.product;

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
                        child: Row(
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
                              child: RambaButton(
                                label: 'Buy now',
                                onTap: _buyNow,
                              ),
                            ),
                          ],
                        ),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _Pill(text: product.category.label, scale: s),
            if (product.tag != null) ...[
              SizedBox(width: 8 * s),
              ProductTag(text: product.tag!, scale: s * 1.1),
            ],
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
        SizedBox(height: 10 * s),
        RatingLine(product: product, scale: s * 1.15),
        SizedBox(height: 14 * s),
        Text(
          formatFrw(product.priceFrw),
          style: rambaText(
            size: 26 * s,
            color: RambaColors.greenText,
            weight: 800,
            letterSpacing: -0.4,
          ),
        ),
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
        GlassCard(
          padding: EdgeInsets.all(14 * s),
          child: Row(
            children: [
              Icon(
                Icons.local_shipping_outlined,
                size: 22 * s,
                color: RambaColors.greenText,
              ),
              SizedBox(width: 12 * s),
              Expanded(
                child: Text(
                  'Prices include taxes. Delivery available nationwide.',
                  style: rambaText(
                    size: 12.6 * s,
                    color: const Color(0xFF2E3A2F),
                    weight: 400,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 22 * s),
      ],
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
