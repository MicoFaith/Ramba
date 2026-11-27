import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/products.dart';
import '../navigation/ramba_route.dart';
import '../theme/ramba_theme.dart';
import '../utils/layout.dart';
import '../widgets/tab_header.dart';
import 'search_results_screen.dart';

/// The Categories tab: one large tile per category.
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
