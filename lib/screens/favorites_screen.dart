import 'package:material_ui/material_ui.dart';

import '../state/favorites.dart';
import '../utils/layout.dart';
import '../widgets/auth_widgets.dart' show AuthPrimaryButton;
import '../widgets/product_grid.dart';
import '../widgets/tab_header.dart';

/// The Favorites tab: every product the person has hearted.
class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key, required this.onBrowse});

  /// Called by the "Browse furniture" button on the empty state.
  final VoidCallback onBrowse;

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
              TabHeader(title: 'Favorites', scale: s),
              Expanded(
                child: ListenableBuilder(
                  listenable: favorites,
                  builder: (context, _) {
                    final saved = favorites.products;
                    if (saved.isEmpty) {
                      return EmptyState(
                        scale: s,
                        icon: Icons.favorite_border_rounded,
                        title: 'No favorites yet',
                        message:
                            'Tap the heart on any piece of furniture to keep it here.',
                        child: SizedBox(
                          width: 200 * s,
                          height: 46,
                          child: AuthPrimaryButton(
                            s: s,
                            label: 'Browse furniture',
                            onTap: onBrowse,
                          ),
                        ),
                      );
                    }
                    return CustomScrollView(
                      physics: const BouncingScrollPhysics(),
                      slivers: [
                        SliverPadding(
                          padding:
                              EdgeInsets.fromLTRB(margin, 4 * s, margin, 20 * s),
                          sliver: SliverProductGrid(
                            products: saved,
                            scale: s,
                            width: constraints.maxWidth - margin * 2,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
