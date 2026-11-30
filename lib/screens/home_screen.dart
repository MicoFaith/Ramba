import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../data/products.dart';
import '../data/video_library.dart';
import '../navigation/ramba_route.dart';
import '../state/app_nav.dart';
import '../state/listings.dart';
import '../state/recent.dart';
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
import 'orders_screen.dart';
import 'search_results_screen.dart';
import 'sell_screen.dart';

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
    ListingKind? kind,
    bool search = false,
  }) {
    Navigator.of(context).push(
      rambaRoute<void>(
        SearchResultsScreen(
          initialQuery: query,
          initialCategory: category,
          initialKind: kind,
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
    // Listings arrive from the server after the screen is first shown.
    return ListenableBuilder(
      listenable: Listenable.merge([listings, recentlyViewed]),
      builder: (context, _) => _buildPage(context),
    );
  }

  Widget _buildPage(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final s = shopScale(width);
        final margin = 14 * s;
        final category = _category;

        final showcase = catalog
            .where((p) =>
                p.imageAsset != null ||
                p.photos.isNotEmpty ||
                VideoLibrary.pathFor(p.id) != null)
            .take(5)
            .toList();
        final recent = [
          for (final id in recentlyViewed.ids) ?productById(id),
        ];
        final budget = catalog
            .where((p) => p.canBuy && p.priceFrw <= 50000)
            .toList()
          ..sort((a, b) => a.priceFrw.compareTo(b.priceFrw));
        final topRated = catalog.where((p) => p.reviews > 0).toList()
          ..sort((a, b) => b.rating.compareTo(a.rating));
        final forRent = catalog.where((p) => p.canRent).toList();
        final donations = catalog.where((p) => p.isDonation).toList();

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
                    onProfile: () => AppTabs.current.value = AppTabs.account,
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
                    padding: EdgeInsets.only(top: 6 * s),
                    child: _QuickLinks(
                      scale: s,
                      edge: margin,
                      onKind: (kind) => _openResults(kind: kind),
                    ),
                  ),
                ),
                if (showcase.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.only(top: 10 * s),
                      child: FadeUp(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SectionHeader(
                              scale: s,
                              title: 'Featured',
                              subtitle: 'Handpicked from Ramba',
                            ),
                            SizedBox(height: 8 * s),
                            HeroCarousel(products: showcase, scale: s),
                          ],
                        ),
                      ),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(margin, 18 * s, margin, 0),
                    child: _SellBanner(scale: s),
                  ),
                ),
                if (recent.isNotEmpty)
                  _section(
                    s: s,
                    width: width,
                    title: 'Recently viewed',
                    subtitle: 'Pick up where you left off',
                    icon: Icons.history_rounded,
                    products: recent,
                  ),
                if (budget.isNotEmpty)
                  _section(
                    s: s,
                    width: width,
                    title: 'Under FRW 50,000',
                    subtitle: 'Good finds that are easy on the pocket',
                    icon: Icons.savings_outlined,
                    products: budget.take(8).toList(),
                    onSeeAll: () => _openResults(kind: ListingKind.sale),
                  ),
                if (forRent.isNotEmpty)
                  _section(
                    s: s,
                    width: width,
                    title: 'Rent it',
                    subtitle: 'Pay by the day, get your deposit back',
                    icon: Icons.event_available_outlined,
                    products: forRent.take(8).toList(),
                    onSeeAll: () => _openResults(kind: ListingKind.rent),
                  ),
                if (donations.isNotEmpty)
                  _section(
                    s: s,
                    width: width,
                    title: 'Free for organisations',
                    subtitle: 'Donated items for schools, churches and charities',
                    icon: Icons.volunteer_activism_outlined,
                    products: donations.take(8).toList(),
                    onSeeAll: () => _openResults(kind: ListingKind.donate),
                  ),
                if (topRated.isNotEmpty)
                  _section(
                    s: s,
                    width: width,
                    title: 'Top rated',
                    subtitle: 'Loved by buyers across Rwanda',
                    icon: Icons.star_rounded,
                    products: topRated.take(6).toList(),
                  ),
                for (final c in ProductCategory.values)
                  if (_count(c) > 0)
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

/// Round shortcuts at the top of the home screen: the ways to shop, plus
/// your orders and selling.
class _QuickLinks extends StatelessWidget {
  const _QuickLinks({
    required this.scale,
    required this.edge,
    required this.onKind,
  });

  final double scale;
  final double edge;
  final void Function(ListingKind kind) onKind;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    void go(Widget screen) =>
        Navigator.of(context).push(rambaRoute<void>(screen));
    final links = <(String, IconData, VoidCallback)>[
      ('Buy', Icons.shopping_bag_outlined, () => onKind(ListingKind.sale)),
      ('Rent', Icons.event_available_outlined, () => onKind(ListingKind.rent)),
      ('Free', Icons.volunteer_activism_outlined, () => onKind(ListingKind.donate)),
      ('Orders', Icons.receipt_long_outlined, () => go(const OrdersScreen())),
      ('Sell', Icons.sell_outlined, () => go(const SellScreen())),
    ];
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: edge - 4 * s),
      child: Row(
        children: [
          for (final (label, icon, onTap) in links)
            Expanded(
              child: Semantics(
                button: true,
                label: label,
                excludeSemantics: true,
                onTap: onTap,
                child: InkResponse(
                  onTap: onTap,
                  radius: 38,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 72),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 50 * s,
                          height: 50 * s,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: glassColor(0.9),
                            border: Border.all(color: Colors.white),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x14000000),
                                blurRadius: 10,
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Icon(
                            icon,
                            size: 23 * s,
                            color: RambaColors.greenText,
                          ),
                        ),
                        SizedBox(height: 5 * s),
                        Text(
                          label,
                          style: rambaText(
                            size: 11.6 * s,
                            color: RambaColors.strongText,
                            weight: 600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
/// Invites people to post their own items to sell, rent or give away.
class _SellBanner extends StatelessWidget {
  const _SellBanner({required this.scale});

  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Semantics(
      button: true,
      label: 'Sell, rent or give away something. Open Sell on Ramba.',
      excludeSemantics: true,
      onTap: () => Navigator.of(context).push(rambaRoute<void>(const SellScreen())),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () =>
              Navigator.of(context).push(rambaRoute<void>(const SellScreen())),
          child: Ink(
            padding: EdgeInsets.all(16 * s),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF3E9A5A), Color(0xFF1F6B36)],
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 46 * s,
                  height: 46 * s,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.2),
                  ),
                  child: Icon(Icons.sell_outlined, size: 24 * s, color: Colors.white),
                ),
                SizedBox(width: 14 * s),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Got something to pass on?',
                        style: rambaText(
                          size: 15 * s,
                          color: Colors.white,
                          weight: 700,
                        ),
                      ),
                      SizedBox(height: 2 * s),
                      Text(
                        'Sell it, rent it out or give it to an organisation. '
                        'Ramba handles payment and delivery.',
                        style: rambaText(
                          size: 12 * s,
                          color: Colors.white.withValues(alpha: 0.9),
                          weight: 400,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 24 * s,
                  color: Colors.white,
                ),
              ],
            ),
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
          '${product.name}, ${product.priceLabel}. Tap to see the product',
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
                                product.priceLabel,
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
