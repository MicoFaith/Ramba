import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/products.dart';
import '../theme/ramba_theme.dart';
import '../utils/format.dart';
import '../utils/layout.dart';
import '../widgets/auth_widgets.dart' show AuthMetrics, AuthPrimaryButton;
import '../widgets/home_widgets.dart' show glassColor;
import '../widgets/liquid_background.dart';
import '../widgets/product_grid.dart';
import '../widgets/ramba_field.dart' show ChoiceChips;
import '../widgets/sheets.dart';

/// Search results: a search box, how many products matched, a sort control
/// and the matching products in two columns.
class SearchResultsScreen extends StatefulWidget {
  const SearchResultsScreen({
    super.key,
    this.initialQuery = '',
    this.initialCategory,
    this.initialKind,
    this.startEditing = false,
  });

  final String initialQuery;
  final ProductCategory? initialCategory;

  /// Show only items to buy, rent or get free.
  final ListingKind? initialKind;

  /// Opens with the keyboard up, ready for typing.
  final bool startEditing;

  @override
  State<SearchResultsScreen> createState() => _SearchResultsScreenState();
}

class _SearchResultsScreenState extends State<SearchResultsScreen> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialQuery);
  final FocusNode _focus = FocusNode();

  late String _query = widget.initialQuery.trim();
  late ProductCategory? _category = widget.initialCategory;
  late ListingKind? _kind = widget.initialKind;

  /// Only for items to buy: the most the person wants to pay (null = any).
  int? _maxPrice;
  SortOption _sort = SortOption.relevance;
  late bool _editing = widget.startEditing;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus && _editing && mounted) {
        setState(() => _editing = false);
      }
    });
    if (_editing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _startEditing() {
    setState(() => _editing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  void _finishEditing() {
    _focus.unfocus();
    setState(() => _editing = false);
  }

  List<Product> get _results {
    final tokens = _query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();

    int rank(Product p) {
      if (tokens.isEmpty) return 0;
      final name = p.name.toLowerCase();
      if (tokens.every(name.startsWith)) return 0;
      if (tokens.every(name.contains)) return 1;
      return 2;
    }

    final matches = catalog.where((p) {
      if (_category != null && p.category != _category) return false;
      if (_kind != null && p.kind != _kind) return false;
      if (_kind == ListingKind.sale &&
          _maxPrice != null &&
          p.priceFrw > _maxPrice!) {
        return false;
      }
      final hay =
          '${p.name} ${p.type} ${p.category.label}'.toLowerCase();
      return tokens.every(hay.contains);
    }).toList();

    switch (_sort) {
      case SortOption.relevance:
        // Dart's sort is not stable, so the catalogue order breaks ties.
        final order = {for (var i = 0; i < catalog.length; i++) catalog[i].id: i};
        matches.sort((a, b) {
          final byRank = rank(a).compareTo(rank(b));
          return byRank != 0 ? byRank : order[a.id]!.compareTo(order[b.id]!);
        });
      case SortOption.priceLow:
        matches.sort((a, b) => a.sortPrice.compareTo(b.sortPrice));
      case SortOption.priceHigh:
        matches.sort((a, b) => b.sortPrice.compareTo(a.sortPrice));
      case SortOption.rating:
        matches.sort((a, b) => b.rating.compareTo(a.rating));
    }
    return matches;
  }

  String get _summary {
    if (_query.isNotEmpty) return 'search results for "$_query"';
    final what = switch (_kind) {
      ListingKind.sale => 'Items to buy',
      ListingKind.rent => 'Items to rent',
      ListingKind.donate => 'Free items',
      null => 'All furniture',
    };
    if (_category != null) return '${_category!.label} \u00B7 $what';
    return what;
  }

  Future<void> _openFilter() async {
    _finishEditing();
    final choice = await showFilterSheet(context, current: _category);
    if (choice == null || !mounted) return;
    setState(() => _category = choice.category);
  }

  Future<void> _openSort() async {
    _finishEditing();
    final choice = await showSortSheet(context, current: _sort);
    if (choice == null || !mounted) return;
    setState(() => _sort = choice);
  }

  void _clearFilters() {
    _controller.clear();
    setState(() {
      _query = '';
      _category = null;
      _kind = null;
      _maxPrice = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final results = _results;

    return Scaffold(
      backgroundColor: RambaColors.authBackground,
      body: LiquidBackground(
        child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AuthMetrics.maxWidth),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final s = shopScale(constraints.maxWidth);
                final margin = 13 * s;
                final gridWidth = constraints.maxWidth - margin * 2;

                return Column(
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        8 * s,
                        8 * s,
                        margin,
                        0,
                      ),
                      child: Row(
                        children: [
                          _BackButton(scale: s),
                          SizedBox(width: 2 * s),
                          Expanded(
                            child: _SearchPill(
                              scale: s,
                              editing: _editing,
                              summary: _summary,
                              controller: _controller,
                              focusNode: _focus,
                              onTapSummary: _startEditing,
                              onChanged: (value) =>
                                  setState(() => _query = value.trim()),
                              onSubmitted: (_) => _finishEditing(),
                              onClear: () {
                                _controller.clear();
                                setState(() => _query = '');
                              },
                              onFilter: _openFilter,
                              filterActive: _category != null,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: CustomScrollView(
                        physics: const BouncingScrollPhysics(),
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        slivers: [
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(
                                margin,
                                10 * s,
                                margin,
                                0,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ChoiceChips<String>(
                                    options: const [
                                      ('all', 'All'),
                                      ('sale', 'Buy'),
                                      ('rent', 'Rent'),
                                      ('donate', 'Free'),
                                    ],
                                    selected: _kind?.name ?? 'all',
                                    onChanged: (value) => setState(() {
                                      _kind = value == 'all'
                                          ? null
                                          : ListingKind.values.byName(value);
                                      if (_kind != ListingKind.sale) {
                                        _maxPrice = null;
                                      }
                                    }),
                                    scale: s,
                                  ),
                                  if (_kind == ListingKind.sale) ...[
                                    SizedBox(height: 8 * s),
                                    ChoiceChips<int>(
                                      options: const [
                                        (0, 'Any price'),
                                        (50000, 'Under 50,000'),
                                        (100000, 'Under 100,000'),
                                        (200000, 'Under 200,000'),
                                      ],
                                      selected: _maxPrice ?? 0,
                                      onChanged: (value) => setState(
                                        () => _maxPrice = value == 0 ? null : value,
                                      ),
                                      scale: s,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(
                                margin + 2 * s,
                                8 * s,
                                margin - 6 * s,
                                0,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Semantics(
                                      liveRegion: true,
                                      child: Text(
                                        results.length == 1
                                            ? '1 result'
                                            : '${results.length} results',
                                        style: rambaText(
                                          size: 12.8 * s,
                                          color: RambaColors.strongText,
                                          weight: 700,
                                        ),
                                      ),
                                    ),
                                  ),
                                  _SortButton(
                                    scale: s,
                                    label: _sort.label,
                                    onTap: _openSort,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (_category != null)
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  left: margin,
                                  right: margin,
                                  bottom: 4 * s,
                                ),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: _ActiveFilter(
                                    scale: s,
                                    category: _category!,
                                    onRemove: () =>
                                        setState(() => _category = null),
                                  ),
                                ),
                              ),
                            ),
                          if (results.isEmpty)
                            SliverFillRemaining(
                              hasScrollBody: false,
                              child: _NoResults(
                                scale: s,
                                onClear: _clearFilters,
                              ),
                            )
                          else
                            SliverPadding(
                              padding: EdgeInsets.fromLTRB(
                                margin,
                                4 * s,
                                margin,
                                16 * s,
                              ),
                              sliver: SliverProductGrid(
                                products: results,
                                scale: s,
                                width: gridWidth,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (!_editing)
                      Padding(
                        padding: EdgeInsets.fromLTRB(margin, 0, margin, 10 * s),
                        child: _InfoBanner(scale: s),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.scale});

  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Tooltip(
      message: 'Back',
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: 'Back',
        excludeSemantics: true,
        onTap: () => Navigator.of(context).maybePop(),
        child: InkResponse(
          radius: 26,
          onTap: () => Navigator.of(context).maybePop(),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: Container(
                width: 32 * s,
                height: 32 * s,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: RambaColors.surfaceRaised,
                  border: Border.all(color: RambaColors.cardBorder),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x12000000),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.arrow_back_rounded,
                  size: 19 * s,
                  color: RambaColors.strongText,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchPill extends StatelessWidget {
  const _SearchPill({
    required this.scale,
    required this.editing,
    required this.summary,
    required this.controller,
    required this.focusNode,
    required this.onTapSummary,
    required this.onChanged,
    required this.onSubmitted,
    required this.onClear,
    required this.onFilter,
    required this.filterActive,
  });

  final double scale;
  final bool editing;
  final String summary;
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onTapSummary;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;
  final VoidCallback onFilter;
  final bool filterActive;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final textStyle = rambaText(
      size: 12.4 * s,
      color: const Color(0xFF2A2A2A),
      weight: 400,
    );

    return AnimatedContainer(
      duration: motion(context, const Duration(milliseconds: 180)),
      constraints: BoxConstraints(minHeight: 44 * s.clamp(1.0, 1.2)),
      decoration: BoxDecoration(
        color: glassColor(0.9),
        borderRadius: BorderRadius.circular(22 * s),
        border: Border.all(
          color: editing ? RambaColors.brandGreen : Colors.white,
          width: editing ? 1.5 : 1,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: editing
                ? Padding(
                    padding: EdgeInsets.only(left: 12 * s),
                    child: Row(
                      children: [
                        Icon(Icons.search_rounded,
                            size: 20 * s, color: RambaColors.greenText),
                        SizedBox(width: 9 * s),
                        Expanded(
                          child: TextField(
                            controller: controller,
                            focusNode: focusNode,
                            onChanged: onChanged,
                            onSubmitted: onSubmitted,
                            textInputAction: TextInputAction.search,
                            style: textStyle,
                            cursorColor: RambaColors.brandGreen,
                            decoration: InputDecoration(
                              hintText: 'Search for furniture...',
                              hintStyle: textStyle.copyWith(
                                color: RambaColors.hint,
                              ),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              isDense: true,
                              contentPadding:
                                  EdgeInsets.symmetric(vertical: 12 * s),
                            ),
                          ),
                        ),
                        ListenableBuilder(
                          listenable: controller,
                          builder: (context, _) => controller.text.isEmpty
                              ? const SizedBox.shrink()
                              : Tooltip(
                                  message: 'Clear search',
                                  child: InkResponse(
                                    radius: 22,
                                    onTap: onClear,
                                    child: SizedBox(
                                      width: 40,
                                      height: 44,
                                      child: Icon(
                                        Icons.close_rounded,
                                        size: 18 * s,
                                        color: RambaColors.mutedText,
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                      ],
                    ),
                  )
                : Semantics(
                    button: true,
                    label: '$summary. Tap to change the search',
                    excludeSemantics: true,
                    onTap: onTapSummary,
                    child: InkWell(
                      borderRadius: BorderRadius.horizontal(
                        left: Radius.circular(12 * s),
                      ),
                      onTap: onTapSummary,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(12 * s, 0, 4 * s, 0),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: 44 * s.clamp(1.0, 1.2),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.search_rounded,
                                  size: 20 * s,
                                  color: RambaColors.greenText),
                              SizedBox(width: 9 * s),
                              Expanded(
                                child: Text(
                                  summary,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textStyle,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
          Tooltip(
            message: 'Filter',
            excludeFromSemantics: true,
            child: Semantics(
              button: true,
              label: filterActive ? 'Filter, one applied' : 'Filter by category',
              excludeSemantics: true,
              onTap: onFilter,
              child: InkResponse(
                radius: 24,
                onTap: onFilter,
                child: SizedBox(
                  width: 46,
                  height: 44,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(Icons.tune_rounded,
                          size: 20 * s, color: RambaColors.greenText),
                      if (filterActive)
                        Positioned(
                          top: 10,
                          right: 11,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: RambaColors.brandGreen,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: RambaColors.surfaceRaised,
                                width: 1.5,
                              ),
                            ),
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

class _SortButton extends StatelessWidget {
  const _SortButton({
    required this.scale,
    required this.label,
    required this.onTap,
  });

  final double scale;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Semantics(
      button: true,
      label: 'Sort by: $label',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: EdgeInsets.only(left: 8 * s, right: 4 * s),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Sort by: $label',
                  style: rambaText(
                    size: 11.2 * s,
                    color: RambaColors.greenText,
                    weight: 500,
                  ),
                ),
                SizedBox(width: 2 * s),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18 * s,
                  color: RambaColors.greenText,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActiveFilter extends StatelessWidget {
  const _ActiveFilter({
    required this.scale,
    required this.category,
    required this.onRemove,
  });

  final double scale;
  final ProductCategory category;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Semantics(
      button: true,
      label: 'Remove ${category.label} filter',
      excludeSemantics: true,
      onTap: onRemove,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onRemove();
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Center(
            widthFactor: 1,
            child: Container(
              padding: EdgeInsets.fromLTRB(11 * s, 6 * s, 8 * s, 6 * s),
              decoration: BoxDecoration(
                color: RambaColors.brandGreen,
                borderRadius: BorderRadius.circular(12 * s),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    category.label,
                    style: rambaText(
                      size: 11.2 * s,
                      color: Colors.white,
                      weight: 600,
                    ),
                  ),
                  SizedBox(width: 5 * s),
                  Icon(Icons.close_rounded, size: 15 * s, color: Colors.white),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NoResults extends StatelessWidget {
  const _NoResults({required this.scale, required this.onClear});

  final double scale;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 32 * s),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 52 * s,
            color: RambaColors.greenText.withValues(alpha: 0.6),
          ),
          SizedBox(height: 14 * s),
          Text(
            'No furniture found',
            textAlign: TextAlign.center,
            style: rambaText(
              size: 16 * s,
              color: RambaColors.strongText,
              weight: 700,
            ),
          ),
          SizedBox(height: 6 * s),
          Text(
            'Try a different word, or remove a filter to see more.',
            textAlign: TextAlign.center,
            style: rambaText(
              size: 12.4 * s,
              color: RambaColors.mutedText,
              weight: 400,
              height: 1.4,
            ),
          ),
          SizedBox(height: 18 * s),
          SizedBox(
            width: 190 * s,
            height: 46,
            child: AuthPrimaryButton(
              s: s,
              label: 'Clear search',
              onTap: onClear,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({required this.scale});

  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Semantics(
      container: true,
      child: Container(
        constraints: BoxConstraints(minHeight: 38 * s),
        padding: EdgeInsets.symmetric(horizontal: 12 * s, vertical: 8 * s),
        decoration: BoxDecoration(
          color: RambaColors.greenTint,
          borderRadius: BorderRadius.circular(12 * s),
          border: Border.all(color: RambaColors.greenTintBorder),
        ),
        child: Row(
          children: [
            ExcludeSemantics(
              child: Icon(
                Icons.info_outline_rounded,
                size: 18 * s,
                color: RambaColors.greenText,
              ),
            ),
            SizedBox(width: 10 * s),
            Expanded(
              child: Text(
                'Ramba holds your payment until you receive the item.',
                style: rambaText(
                  size: 10.6 * s,
                  color: const Color(0xFF2E3A2F),
                  weight: 400,
                  height: 1.3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
