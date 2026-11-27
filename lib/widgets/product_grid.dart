import 'package:material_ui/material_ui.dart';

import '../data/products.dart';
import '../utils/format.dart';
import 'product_widgets.dart';

/// Two-column grid of product cards, for use inside a [CustomScrollView].
/// [width] is the width the grid will have on screen.
class SliverProductGrid extends StatelessWidget {
  const SliverProductGrid({
    super.key,
    required this.products,
    required this.scale,
    required this.width,
  });

  final List<Product> products;
  final double scale;
  final double width;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final gap = 12 * s;
    final cardWidth = (width - gap) / 2;
    final extent = ProductCard.heightFor(cardWidth, s, textScaleOf(context));

    return SliverGrid(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: gap,
        crossAxisSpacing: gap,
        mainAxisExtent: extent,
      ),
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final product = products[index];
          return FadeUp(
            key: ValueKey(product.id),
            delay: Duration(milliseconds: 40 * (index % 2)),
            child: ProductCard(product: product, scale: s),
          );
        },
        childCount: products.length,
      ),
    );
  }
}

/// A horizontal row of product cards that scrolls sideways. The next card
/// always peeks in from the edge so it is clear there is more.
class ProductRow extends StatelessWidget {
  const ProductRow({
    super.key,
    required this.products,
    required this.scale,
    required this.width,
    this.edge = 14,
  });

  final List<Product> products;
  final double scale;

  /// Width of the screen area.
  final double width;

  /// Left and right padding in design pixels.
  final double edge;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final gap = 12 * s;
    final padding = edge * s;
    // About two and a third cards fit.
    final cardWidth = (width - padding - gap * 2) / 2.3;
    final height = ProductCard.heightFor(cardWidth, s, textScaleOf(context));

    return SizedBox(
      // Room for the shadow above and below the cards.
      height: height + 22 * s,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(padding, 6 * s, padding, 16 * s),
        itemCount: products.length,
        separatorBuilder: (context, _) => SizedBox(width: gap),
        itemBuilder: (context, index) => SizedBox(
          width: cardWidth,
          height: height,
          child: ProductCard(product: products[index], scale: s),
        ),
      ),
    );
  }
}

/// Fades a child in while it rises a few pixels. Skipped when the person
/// has asked for reduced motion.
class FadeUp extends StatefulWidget {
  const FadeUp({super.key, required this.child, this.delay = Duration.zero});

  final Widget child;
  final Duration delay;

  @override
  State<FadeUp> createState() => _FadeUpState();
}

class _FadeUpState extends State<FadeUp> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      Future<void>.delayed(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    return FadeTransition(
      opacity: curve,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.06),
          end: Offset.zero,
        ).animate(curve),
        child: widget.child,
      ),
    );
  }
}
