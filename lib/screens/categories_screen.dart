import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/products.dart';
import '../navigation/ramba_route.dart';
import '../theme/ramba_theme.dart';
import '../utils/layout.dart';
import '../widgets/tab_header.dart';
import 'search_results_screen.dart';

/// The Categories tab: ways to shop (buy, rent, free) and one tile per category.
class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final s = shopScale(constraints.maxWidth);
        final margin = 13 * s;

        return SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TabHeader(title: 'Categories', scale: s),
              _KindRow(scale: s, margin: margin),
              Expanded(
                child: GridView.count(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(margin, 4 * s, margin, 20 * s),
                  crossAxisCount: 2,
                  mainAxisSpacing: 11 * s,
                  crossAxisSpacing: 11 * s,
                  childAspectRatio: 1.05,
                  children: [
                    for (final category in ProductCategory.values)
                      _CategoryTile(category: category, scale: s),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Three big shortcuts: items to buy, rent or get free.
class _KindRow extends StatelessWidget {
  const _KindRow({required this.scale, required this.margin});

  final double scale;
  final double margin;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final tiles = <(String, IconData, ListingKind)>[
      ('Buy', Icons.shopping_bag_outlined, ListingKind.sale),
      ('Rent', Icons.event_available_outlined, ListingKind.rent),
      ('Free', Icons.volunteer_activism_outlined, ListingKind.donate),
    ];
    return Padding(
      padding: EdgeInsets.fromLTRB(margin, 0, margin, 12 * s),
      child: Row(
        children: [
          for (var i = 0; i < tiles.length; i++) ...[
            if (i > 0) SizedBox(width: 10 * s),
            Expanded(
              child: Semantics(
                button: true,
                label: 'Browse items to ${tiles[i].$1.toLowerCase()}',
                excludeSemantics: true,
                child: Material(
                  color: RambaColors.brandGreen,
                  borderRadius: BorderRadius.circular(16 * s),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16 * s),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      Navigator.of(context).push(
                        rambaRoute<void>(
                          SearchResultsScreen(initialKind: tiles[i].$3),
                        ),
                      );
                    },
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 64),
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 10 * s),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(tiles[i].$2, size: 22 * s, color: Colors.white),
                            SizedBox(height: 4 * s),
                            Text(
                              tiles[i].$1,
                              style: rambaText(
                                size: 13 * s,
                                color: Colors.white,
                                weight: 700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.category, required this.scale});

  final ProductCategory category;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final count = catalog.where((p) => p.category == category).length;
    final countText = count == 1 ? '1 item' : '$count items';

    return Semantics(
      button: true,
      label: '${category.label}, $countText',
      excludeSemantics: true,
      child: Material(
        color: const Color(0xB8FFFFFF),
        borderRadius: BorderRadius.circular(20 * s),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20 * s),
            border: Border.all(color: Colors.white),
            boxShadow: const [
              BoxShadow(
                color: Color(0x12000000),
                blurRadius: 8,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(20 * s),
            onTap: () {
              HapticFeedback.selectionClick();
              Navigator.of(context).push(
                rambaRoute<void>(SearchResultsScreen(initialCategory: category)),
              );
            },
            child: Padding(
              padding: EdgeInsets.all(14 * s),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 46 * s,
                    height: 46 * s,
                    decoration: const BoxDecoration(
                      color: RambaColors.greenTint,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      category.icon,
                      size: 24 * s,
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
                          size: 14.5 * s,
                          color: RambaColors.strongText,
                          weight: 600,
                        ),
                      ),
                      SizedBox(height: 2 * s),
                      Text(
                        countText,
                        style: rambaText(
                          size: 11.4 * s,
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
