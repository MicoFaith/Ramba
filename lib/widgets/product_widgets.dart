import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/products.dart';
import '../data/video_library.dart';
import '../state/app_nav.dart';
import '../state/cart.dart';
import '../state/favorites.dart';
import '../theme/ramba_theme.dart';
import '../utils/format.dart';
import 'product_media.dart';

/// A product photo. Shows a calm placeholder while a product has no photo
/// (or the photo fails to load), and fades the photo in when it is ready.
class ProductImage extends StatelessWidget {
  const ProductImage({
    super.key,
    required this.product,
    required this.scale,
    this.alignment = Alignment.center,
  });

  final Product product;
  final double scale;

  /// Which part of the photo stays visible when it has to be cropped.
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final asset = product.imageAsset;
    final photo = product.photos.isEmpty ? null : product.photos.first;
    if (asset == null && photo == null) return _placeholder(context);

    Widget fade(
      BuildContext context,
      Widget child,
      int? frame,
      bool wasSynchronouslyLoaded,
    ) {
      if (wasSynchronouslyLoaded) return child;
      return AnimatedOpacity(
        opacity: frame == null ? 0 : 1,
        duration: motion(context, const Duration(milliseconds: 250)),
        child: child,
      );
    }

    if (asset == null) {
      return Image.network(
        photo!,
        fit: BoxFit.cover,
        alignment: alignment,
        filterQuality: FilterQuality.medium,
        semanticLabel: product.name,
        gaplessPlayback: true,
        frameBuilder: (context, child, frame, sync) =>
            fade(context, child, frame, sync),
        errorBuilder: (context, error, stack) => _placeholder(context),
      );
    }
    return Image.asset(
      asset,
      fit: BoxFit.cover,
      alignment: alignment,
      filterQuality: FilterQuality.high,
      semanticLabel: product.name,
      gaplessPlayback: true,
      frameBuilder: (context, child, frame, sync) =>
          fade(context, child, frame, sync),
      errorBuilder: (context, error, stack) => _placeholder(context),
    );
  }

  /// A soft colour for each kind of item, so the grid does not look flat.
  static List<Color> _tint(ProductCategory category) => switch (category) {
        ProductCategory.livingRoom => const [Color(0xFFF8F3E9), Color(0xFFE6D9BE)],
        ProductCategory.bedroom => const [Color(0xFFF1F3FA), Color(0xFFD3DAEE)],
        ProductCategory.dining => const [Color(0xFFFAF1EB), Color(0xFFEBD3C4)],
        ProductCategory.storage => const [Color(0xFFF4F7F2), Color(0xFFD5E0D3)],
        ProductCategory.equipment => const [Color(0xFFF5F0F8), Color(0xFFDDD0E6)],
      };

  Widget _placeholder(BuildContext context) {
    return Semantics(
      label: product.name,
      image: true,
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0, -0.2),
              radius: 0.95,
              colors: _tint(product.category),
            ),
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64 * scale,
                  height: 64 * scale,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.85),
                    shape: BoxShape.circle,
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x1A268243),
                        blurRadius: 18,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Icon(
                    product.category.icon,
                    size: 32 * scale,
                    color: RambaColors.greenText,
                  ),
                ),
                SizedBox(height: 8 * scale),
                Text(
                  product.type,
                  maxLines: 1,
                  style: rambaText(
                    size: 10.5 * scale,
                    color: RambaColors.greenText.withValues(alpha: 0.8),
                    weight: 600,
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

/// The heart that saves a product. A white glass circle that sits on the
/// product photo. Bounces when saved and gives a small vibration. The
/// tappable area is at least 44 x 44.
class FavoriteButton extends StatefulWidget {
  const FavoriteButton({
    super.key,
    required this.product,
    required this.scale,
    this.diameter = 30,
  });

  final Product product;
  final double scale;

  /// Size of the visible circle in design pixels.
  final double diameter;

  @override
  State<FavoriteButton> createState() => _FavoriteButtonState();
}

class _FavoriteButtonState extends State<FavoriteButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bounce = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  );

  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.3), weight: 40),
    TweenSequenceItem(tween: Tween(begin: 1.3, end: 1.0), weight: 60),
  ]).animate(CurvedAnimation(parent: _bounce, curve: Curves.easeOut));

  @override
  void dispose() {
    _bounce.dispose();
    super.dispose();
  }

  void _toggle() {
    HapticFeedback.selectionClick();
    final adding = !favorites.contains(widget.product.id);
    favorites.toggle(widget.product.id);
    if (adding && !MediaQuery.disableAnimationsOf(context)) {
      _bounce.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final diameter = widget.diameter * widget.scale;

    return ListenableBuilder(
      listenable: favorites,
      builder: (context, _) {
        final saved = favorites.contains(widget.product.id);

        return Semantics(
          button: true,
          toggled: saved,
          label: 'Save ${widget.product.name} to favorites',
          onTap: _toggle,
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _toggle,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: ScaleTransition(
                  scale: _scale,
                  child: AnimatedContainer(
                    duration:
                        motion(context, const Duration(milliseconds: 180)),
                    width: diameter,
                    height: diameter,
                    decoration: BoxDecoration(
                      color: saved
                          ? RambaColors.brandGreen
                          : Colors.white.withValues(alpha: 0.88),
                      shape: BoxShape.circle,
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x1A000000),
                          blurRadius: 6,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Icon(
                      saved ? Icons.favorite : Icons.favorite_border,
                      size: diameter * 0.56,
                      color: saved ? Colors.white : const Color(0xFF3A3A3A),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Shows the "added to cart" message with a shortcut to the cart.
void showAddedToCart(BuildContext context, Product product) {
  final messenger = ScaffoldMessenger.of(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('${product.name} added to cart'),
        duration: const Duration(seconds: 3),
        action: SnackBarAction(
          label: 'View cart',
          textColor: const Color(0xFF9FE0B1),
          onPressed: () => openCart(context),
        ),
      ),
    );
}

/// Round button that adds a product to the cart. Shows how many are in the
/// cart once there is at least one.
class AddToCartButton extends StatelessWidget {
  const AddToCartButton({
    super.key,
    required this.product,
    required this.scale,
    this.diameter = 32,
  });

  final Product product;
  final double scale;
  final double diameter;

  void _add(BuildContext context) {
    HapticFeedback.lightImpact();
    cart.add(product);
    showAddedToCart(context, product);
  }

  @override
  Widget build(BuildContext context) {
    final size = diameter * scale;

    return ListenableBuilder(
      listenable: cart,
      builder: (context, _) {
        final count = cart.quantityOf(product.id);
        final inCart = count > 0;

        return Semantics(
          button: true,
          label: inCart
              ? 'Add another ${product.name} to cart, $count in cart'
              : 'Add ${product.name} to cart',
          onTap: () => _add(context),
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _add(context),
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: AnimatedContainer(
                  duration: motion(context, const Duration(milliseconds: 220)),
                  curve: Curves.easeOutBack,
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    color: inCart ? RambaColors.brandGreen : Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: RambaColors.brandGreen,
                      width: 1.5,
                    ),
                  ),
                  child: AnimatedSwitcher(
                    duration: motion(context, const Duration(milliseconds: 200)),
                    transitionBuilder: (child, animation) =>
                        ScaleTransition(scale: animation, child: child),
                    child: inCart
                        ? Text(
                            '$count',
                            key: ValueKey(count),
                            style: rambaText(
                              size: 13 * scale,
                              color: Colors.white,
                              weight: 700,
                            ),
                          )
                        : Icon(
                            Icons.add_rounded,
                            key: const ValueKey('add'),
                            size: size * 0.62,
                            color: RambaColors.brandGreen,
                          ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Star, rating and number of reviews, for example "4.8 (32)".
class RatingLine extends StatelessWidget {
  const RatingLine({super.key, required this.product, required this.scale});

  final Product product;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label:
          'Rated ${product.rating.toStringAsFixed(1)} out of 5, ${product.reviews} reviews',
      child: ExcludeSemantics(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.star_rounded,
                  size: 14 * scale, color: const Color(0xFFE0A100)),
              SizedBox(width: 2 * scale),
              Text(
                product.rating.toStringAsFixed(1),
                style: rambaText(
                  size: 11 * scale,
                  color: const Color(0xFF2A2A2A),
                  weight: 600,
                ),
              ),
              SizedBox(width: 4 * scale),
              Text(
                '(${product.reviews})',
                style: rambaText(
                  size: 10.6 * scale,
                  color: RambaColors.mutedText,
                  weight: 400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A small label such as "New" or "Popular" on top of a photo.
class ProductTag extends StatelessWidget {
  const ProductTag({super.key, required this.text, required this.scale});

  final String text;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8 * scale, vertical: 3 * scale),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: rambaText(
          size: 10 * scale,
          color: RambaColors.greenText,
          weight: 700,
        ),
      ),
    );
  }
}

/// The card used everywhere products are listed: photo, name, rating, price
/// and a quick "add to cart" button. Tapping it opens the product page.
class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product, required this.scale});

  final Product product;
  final double scale;

  static const double imageAspect = 0.86;
  static const double _pad = 5;

  /// Height of a card of the given [width], so rows and grids can reserve it.
  static double heightFor(double width, double scale, double textScale) {
    final s = scale;
    final imageWidth = width - 2 * _pad * s - 2;
    return 2 +
        2 * _pad * s +
        imageWidth / imageAspect +
        _detailsHeight(s, textScale);
  }

  static double _nameHeight(double s, double ts) => 12.4 * s * 1.3 * ts;
  static double _ratingHeight(double s, double ts) => 15 * s * ts;

  static double _detailsHeight(double s, double ts) =>
      9 * s + _nameHeight(s, ts) + 2 * s + _ratingHeight(s, ts) + 46 + 2 * s;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final ts = textScaleOf(context);
    final hasVideo = VideoLibrary.pathFor(product.id) != null;

    return Semantics(
      container: true,
      explicitChildNodes: true,
      button: true,
      onTap: () => openProduct(context, product),
      label:
          '${product.name}, ${product.badge ?? product.type}, ${product.priceLabel}, ${product.reviews > 0 ? 'rated ${product.rating.toStringAsFixed(1)}' : 'sold by ${product.sellerName}'}',
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18 * s),
          border: Border.all(color: Colors.white.withValues(alpha: 0.85)),
          color: Colors.white.withValues(alpha: 0.62),
          boxShadow: const [
            BoxShadow(
              color: Color(0x14000000),
              blurRadius: 18,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(18 * s),
            onTap: () => openProduct(context, product),
            child: Padding(
              padding: EdgeInsets.all(_pad * s),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AspectRatio(
                    aspectRatio: imageAspect,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14 * s),
                          child: ExcludeSemantics(
                            child: ProductMedia(
                              product: product,
                              scale: s,
                              alignment: const Alignment(0, 0.35),
                            ),
                          ),
                        ),
                        if (product.badge != null)
                          Positioned(
                            top: 8 * s,
                            left: 8 * s,
                            child: ExcludeSemantics(
                              child: ProductTag(text: product.badge!, scale: s),
                            ),
                          ),
                        if (hasVideo)
                          Positioned(
                            bottom: 8 * s,
                            left: 8 * s,
                            child: ExcludeSemantics(
                              child: Icon(
                                Icons.play_circle_fill_rounded,
                                size: 24 * s,
                                color: Colors.white,
                                shadows: const [
                                  Shadow(blurRadius: 6, color: Color(0x66000000)),
                                ],
                              ),
                            ),
                          ),
                        // The heart's 44 x 44 area is centred on the corner.
                        Positioned(
                          top: 4 * s - (44 - 30 * s) / 2,
                          right: 4 * s - (44 - 30 * s) / 2,
                          child: FavoriteButton(product: product, scale: s),
                        ),
                      ],
                    ),
                  ),
                  ExcludeSemantics(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(5 * s, 9 * s, 0, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Long names shrink slightly instead of being cut.
                          SizedBox(
                            height: _nameHeight(s, ts),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                product.name,
                                maxLines: 1,
                                style: rambaText(
                                  size: 12.4 * s,
                                  color: RambaColors.strongText,
                                  weight: 600,
                                  height: 1.3,
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: 2 * s),
                          SizedBox(
                            height: _ratingHeight(s, ts),
                            child: product.reviews > 0
                                ? RatingLine(product: product, scale: s)
                                : SellerLine(product: product, scale: s),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.only(left: 5 * s, top: 0),
                    child: SizedBox(
                      height: 46,
                      child: Row(
                        children: [
                          Expanded(
                            child: ExcludeSemantics(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  product.priceLabel,
                                  maxLines: 1,
                                  style: rambaText(
                                    size: 13.6 * s,
                                    color: RambaColors.greenText,
                                    weight: 700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (product.canBuy)
                            AddToCartButton(product: product, scale: s)
                          else
                            OpenItemButton(product: product, scale: s),
                        ],
                      ),
                    ),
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

/// "Sandrine, Gasabo": who sells it and where, shown on cards of items that have no reviews.
class SellerLine extends StatelessWidget {
  const SellerLine({super.key, required this.product, required this.scale});

  final Product product;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        '${product.sellerName} \u00B7 ${product.district}',
        maxLines: 1,
        style: rambaText(
          size: 10.8 * scale,
          color: RambaColors.mutedText,
          weight: 400,
        ),
      ),
    );
  }
}

/// The round arrow on cards of items that cannot go in the cart (rent only or
/// donations). It opens the item page.
class OpenItemButton extends StatelessWidget {
  const OpenItemButton({super.key, required this.product, required this.scale});

  final Product product;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final size = 32 * scale;
    return ExcludeSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => openProduct(context, product),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: RambaColors.brandGreen, width: 1.5),
              ),
              child: Icon(
                Icons.arrow_forward_rounded,
                size: size * 0.55,
                color: RambaColors.brandGreen,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
