import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../data/products.dart';
import '../data/video_library.dart';
import '../navigation/ramba_route.dart';
import '../state/app_nav.dart';
import '../theme/ramba_theme.dart';
import '../utils/format.dart';
import '../utils/layout.dart';
import '../widgets/home_widgets.dart';
import '../widgets/product_grid.dart';
import '../widgets/product_media.dart';
import '../widgets/product_widgets.dart';
import '../widgets/ramba_logo.dart';
import '../widgets/sheets.dart';
import 'notifications_screen.dart';
import 'profile_screen.dart';
import 'search_results_screen.dart';

/// The first screen after signing in: search, a showcase of new products,
/// and every category laid out as rows of cards that scroll down the page.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  ProductCategory? _category;

  void _openResults({
    String query = '',
    ProductCategory? category,
    bool search = false,
  }) {
    Navigator.of(context).push(
      rambaRoute<void>(
        SearchResultsScreen(
          initialQuery: query,
          initialCategory: category,
          startEditing: search,
        ),
      ),
    );
  }

  Future<void> _openFilter() async {
    final choice = await showFilterSheet(context, current: _category);
    if (choice == null || !mounted) return;
    setState(() => _category = choice.category);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final s = shopScale(width);
        final margin = 14 * s;
        final category = _category;

        final showcase = catalog
            .where((p) =>
                p.imageAsset != null || VideoLibrary.pathFor(p.id) != null)
            .take(5)
            .toList();
        final topRated = [...catalog]
          ..sort((a, b) => b.rating.compareTo(a.rating));

        return SafeArea(
          bottom: false,
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.only(top: 8 * s, bottom: 4 * s),
                  child: Center(
                    child: RambaHomeLogo(
                      scale: s * 0.82,
                      color: RambaColors.brandGreen,
                    ),
                  ),
                ),
              ),
              SliverPersistentHeader(
                pinned: true,
                delegate: _HeaderDelegate(
                  scale: s,
                  margin: margin,
                  child: HomeHeaderRow(
                    scale: s,
                    onSearch: () => _openResults(search: true),
                    onFilter: _openFilter,
                    onNotifications: () => Navigator.of(context).push(
                      rambaRoute<void>(const NotificationsScreen()),
                    ),
                    onProfile: () => Navigator.of(context).push(
                      rambaRoute<void>(const ProfileScreen()),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.only(top: 2 * s),
                  child: CategoryChips(
                    scale: s,
                    edgePadding: margin,
                    selected: category,
                    onSelected: (value) => setState(() => _category = value),
                  ),
                ),
              ),
              if (category == null) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.only(top: 10 * s),
                    child: FadeUp(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SectionHeader(
                            scale: s,
                            title: 'New this week',
                            subtitle: 'Fresh pieces, ready to take home',
                          ),
                          SizedBox(height: 8 * s),
                          HeroCarousel(products: showcase, scale: s),
                        ],
                      ),
                    ),
                  ),
                ),
                _section(
                  s: s,
                  width: width,
                  title: 'Top rated',
                  subtitle: 'Loved by buyers across Rwanda',
                  icon: Icons.star_rounded,
                  products: topRated.take(6).toList(),
                ),
                for (final c in ProductCategory.values)
                  _section(
                    s: s,
                    width: width,
                    title: c.label,
                    subtitle:
                        '${_count(c)} ${_count(c) == 1 ? 'item' : 'items'}',
                    icon: c.icon,
                    products:
                        catalog.where((p) => p.category == c).toList(),
                    onSeeAll: () => _openResults(category: c),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.only(top: 22 * s, bottom: 12 * s),
                    child: SectionHeader(
                      scale: s,
                      title: 'Explore all furniture',
                      subtitle: '${catalog.length} pieces to browse',
                    ),
                  ),
                ),
              ] else
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.only(top: 14 * s, bottom: 12 * s),
                    child: SectionHeader(
                      scale: s,
                      title: category.label,
                      subtitle:
                          '${_count(category)} ${_count(category) == 1 ? 'item' : 'items'}',
                      icon: category.icon,
                      onSeeAll: () => _openResults(category: category),
                    ),
                  ),
                ),
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: margin),
                sliver: SliverProductGrid(
                  products: category == null
                      ? catalog
                      : catalog.where((p) => p.category == category).toList(),
                  scale: s,
                  width: width - margin * 2,
                ),
              ),
              SliverToBoxAdapter(child: SizedBox(height: 28 * s)),
            ],
          ),
        );
      },
    );
  }

  int _count(ProductCategory category) =>
      catalog.where((p) => p.category == category).length;

  Widget _section({
    required double s,
    required double width,
    required String title,
    required String subtitle,
    required IconData icon,
    required List<Product> products,
    VoidCallback? onSeeAll,
  }) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.only(top: 20 * s),
        child: FadeUp(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeader(
                scale: s,
                title: title,
                subtitle: subtitle,
                icon: icon,
                onSeeAll: onSeeAll,
              ),
              SizedBox(height: 4 * s),
              ProductRow(products: products, scale: s, width: width),
            ],
          ),
        ),
      ),
    );
  }
}

/// Keeps the notification bell, search box and profile picture at the top
/// while the page scrolls, over a frosted glass strip.
class _HeaderDelegate extends SliverPersistentHeaderDelegate {
  _HeaderDelegate({
    required this.scale,
    required this.margin,
    required this.child,
  });

  final double scale;
  final double margin;
  final Widget child;

  double get _extent => HomeHeaderRow.heightFor(scale) + 10 * scale;

  @override
  double get minExtent => _extent;

  @override
  double get maxExtent => _extent;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedOpacity(
          opacity: overlapsContent ? 1 : 0,
          duration: motion(context, const Duration(milliseconds: 200)),
          child: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                decoration: BoxDecoration(
                  color: glassColor(0.6),
                  border: const Border(
                    bottom: BorderSide(color: Color(0x80FFFFFF)),
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(margin - 8, 5 * scale, margin - 8, 5 * scale),
          child: child,
        ),
      ],
    );
  }

  @override
  bool shouldRebuild(_HeaderDelegate oldDelegate) =>
      oldDelegate.scale != scale || oldDelegate.margin != margin;
}

/// A swiping showcase of big product cards. Plays product videos when there
/// are any, and slowly drifts the photos when there are not.
class HeroCarousel extends StatefulWidget {
  const HeroCarousel({super.key, required this.products, required this.scale});

  final List<Product> products;
  final double scale;

  @override
  State<HeroCarousel> createState() => _HeroCarouselState();
}

class _HeroCarouselState extends State<HeroCarousel> {
  final PageController _controller = PageController(viewportFraction: 0.88);
  Timer? _timer;
  int _page = 0;
  bool _touching = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timer?.cancel();
    if (!MediaQuery.disableAnimationsOf(context) && widget.products.length > 1) {
      _timer = Timer.periodic(const Duration(seconds: 5), (_) => _advance());
    }
  }

  void _advance() {
    if (!mounted || _touching || !_controller.hasClients) return;
    final next = (_page + 1) % widget.products.length;
    _controller.animateToPage(
      next,
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.scale;
    final count = widget.products.length;
    if (count == 0) return const SizedBox.shrink();

    return Column(
      children: [
        SizedBox(
          height: 224 * s,
          child: Listener(
            onPointerDown: (_) => _touching = true,
            onPointerUp: (_) => _touching = false,
            onPointerCancel: (_) => _touching = false,
            child: PageView.builder(
              controller: _controller,
              physics: const BouncingScrollPhysics(),
              itemCount: count,
              onPageChanged: (page) => setState(() => _page = page),
              itemBuilder: (context, index) => AnimatedBuilder(
                animation: _controller,
                builder: (context, child) {
                  var distance = 0.0;
                  if (_controller.hasClients &&
                      _controller.position.haveDimensions) {
                    distance = ((_controller.page ?? _page.toDouble()) - index)
                        .abs()
                        .clamp(0.0, 1.0);
                  } else if (index != 0) {
                    distance = 1;
                  }
                  return Transform.scale(
                    scale: 1 - 0.06 * distance,
                    child: Opacity(opacity: 1 - 0.25 * distance, child: child),
                  );
                },
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 5 * s),
                  child: _HeroCard(
                    product: widget.products[index],
                    scale: s,
                    active: index == _page,
                  ),
                ),
              ),
            ),
          ),
        ),
        SizedBox(height: 4 * s),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < count; i++)
              AnimatedContainer(
                duration: motion(context, const Duration(milliseconds: 260)),
                curve: Curves.easeOutCubic,
                margin: EdgeInsets.symmetric(horizontal: 3 * s, vertical: 8 * s),
                width: (i == _page ? 20 : 7) * s,
                height: 7 * s,
                decoration: BoxDecoration(
                  color: i == _page
                      ? RambaColors.brandGreen
                      : RambaColors.brandGreen.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.product,
    required this.scale,
    required this.active,
  });

  final Product product;
  final double scale;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final radius = BorderRadius.circular(24 * s);

    return Semantics(
      button: true,
      label:
          '${product.name}, ${formatFrw(product.priceFrw)}. Tap to see the product',
      excludeSemantics: true,
      onTap: () => openProduct(context, product),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: const [
            BoxShadow(
              color: Color(0x26000000),
              blurRadius: 22,
              offset: Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => openProduct(context, product),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ProductMedia(
                    product: product,
                    scale: s,
                    playVideo: active,
                    drift: active,
                    alignment: const Alignment(0, 0.15),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.45, 1],
                        colors: [Color(0x00000000), Color(0xB3000000)],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 12 * s,
                    left: 12 * s,
                    child: ProductTag(
                      text: product.tag ?? product.type,
                      scale: s * 1.1,
                    ),
                  ),
                  Positioned(
                    left: 16 * s,
                    right: 16 * s,
                    bottom: 14 * s,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                product.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: rambaText(
                                  size: 19 * s,
                                  color: Colors.white,
                                  weight: 700,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              SizedBox(height: 2 * s),
                              Text(
                                formatFrw(product.priceFrw),
                                style: rambaText(
                                  size: 14 * s,
                                  color: Colors.white,
                                  weight: 500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: 10 * s),
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 16 * s,
                            vertical: 10 * s,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: Text(
                            'Shop now',
                            style: rambaText(
                              size: 12.6 * s,
                              color: RambaColors.greenText,
                              weight: 700,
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
    );
  }
}
