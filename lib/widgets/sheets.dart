import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/products.dart';
import '../theme/ramba_theme.dart';
import 'auth_widgets.dart' show AuthPrimaryButton;

enum SortOption {
  relevance('Relevance'),
  priceLow('Price: low to high'),
  priceHigh('Price: high to low'),
  rating('Top rated');

  const SortOption(this.label);

  final String label;
}

/// Chosen category, where null means "All".
typedef CategoryChoice = ({ProductCategory? category});

Future<T?> _showRambaSheet<T>(BuildContext context, WidgetBuilder builder) {
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: RambaColors.authBackground,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 430),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: builder,
  );
}

/// Lets the person pick a category. Returns null if the sheet is dismissed.
Future<CategoryChoice?> showFilterSheet(
  BuildContext context, {
  ProductCategory? current,
}) {
  return _showRambaSheet<CategoryChoice>(
    context,
    (context) => _FilterSheet(current: current),
  );
}

/// Lets the person pick how results are ordered.
Future<SortOption?> showSortSheet(
  BuildContext context, {
  required SortOption current,
}) {
  return _showRambaSheet<SortOption>(
    context,
    (context) => _SortSheet(current: current),
  );
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 38,
        height: 4,
        margin: const EdgeInsets.only(top: 10, bottom: 14),
        decoration: BoxDecoration(
          color: const Color(0xFFBDBDBD),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

class _SheetTitle extends StatelessWidget {
  const _SheetTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Text(
        text,
        style: rambaText(
          size: 18,
          color: RambaColors.strongText,
          weight: 700,
        ),
      ),
    );
  }
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.current});

  final ProductCategory? current;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late ProductCategory? _selected = widget.current;

  @override
  Widget build(BuildContext context) {
    final options = <ProductCategory?>[null, ...ProductCategory.values];

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SheetHandle(),
            const _SheetTitle('Filter by category'),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final option in options)
                  ChoiceChip(
                      label: Text(option?.label ?? 'All'),
                      avatar: Icon(
                        option?.icon ?? Icons.grid_view_rounded,
                        size: 18,
                        color: _selected == option
                            ? Colors.white
                            : RambaColors.greenText,
                      ),
                      showCheckmark: false,
                      selected: _selected == option,
                      selectedColor: RambaColors.brandGreen,
                      backgroundColor: Colors.white.withValues(alpha: 0.4),
                      side: BorderSide(
                        color: _selected == option
                            ? RambaColors.brandGreen
                            : RambaColors.chipBorder,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 8,
                      ),
                      labelStyle: rambaText(
                        size: 14,
                        color: _selected == option
                            ? Colors.white
                            : const Color(0xFF232323),
                        weight: 500,
                      ),
                      onSelected: (_) {
                        HapticFeedback.selectionClick();
                        setState(() => _selected = option);
                      },
                    ),
              ],
            ),
            const SizedBox(height: 22),
            SizedBox(
              height: 48,
              child: AuthPrimaryButton(
                label: 'Show results',
                s: 1.1,
                onTap: () => Navigator.of(context).pop((
                  category: _selected,
                )),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SortSheet extends StatelessWidget {
  const _SortSheet({required this.current});

  final SortOption current;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SheetHandle(),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: _SheetTitle('Sort by'),
            ),
            const SizedBox(height: 6),
            for (final option in SortOption.values)
              ListTile(
                  selected: option == current,
                  selectedColor: RambaColors.greenText,
                  minTileHeight: 52,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  title: Text(
                    option.label,
                    style: rambaText(
                      size: 15,
                      color: option == current
                          ? RambaColors.greenText
                          : RambaColors.strongText,
                      weight: option == current ? 700 : 500,
                    ),
                  ),
                  trailing: option == current
                      ? const Icon(
                          Icons.check_rounded,
                          color: RambaColors.greenText,
                        )
                      : null,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    Navigator.of(context).pop(option);
                  },
                ),
          ],
        ),
      ),
    );
  }
}
