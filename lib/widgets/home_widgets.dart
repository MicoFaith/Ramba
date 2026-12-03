import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/products.dart';
import '../state/notifications.dart';
import '../state/session.dart';
import '../theme/ramba_theme.dart';
import '../utils/format.dart';

/// Soft shopfront fill used on bars and buttons over the background. A hint of
/// warm cream keeps it from looking like cold grey glass.
Color glassColor([double opacity = 0.82]) =>
    RambaColors.cardFill.withValues(alpha: opacity);

/// The row at the top of the home screen: notifications on the left, the
/// search box in the middle and the profile picture on the right.
class HomeHeaderRow extends StatelessWidget {
  const HomeHeaderRow({
    super.key,
    required this.scale,
    required this.onSearch,
    required this.onFilter,
    required this.onNotifications,
    required this.onProfile,
  });

  final double scale;
  final VoidCallback onSearch;
  final VoidCallback onFilter;
  final VoidCallback onNotifications;
  final VoidCallback onProfile;

  /// Height of the whole row, so a pinned header can reserve it.
  static double heightFor(double scale) => 52 * scale.clamp(1.0, 1.25);

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final h = heightFor(s);

    return SizedBox(
      height: h,
      child: Row(
        children: [
          _NotificationButton(size: h * 0.86, onTap: onNotifications),
          SizedBox(width: 8 * s),
          Expanded(
            child: _SearchPill(scale: s, onSearch: onSearch, onFilter: onFilter),
          ),
          SizedBox(width: 8 * s),
          _ProfileButton(size: h * 0.86, onTap: onProfile),
        ],
      ),
    );
  }
}

class _GlassCircle extends StatelessWidget {
  const _GlassCircle({required this.size, required this.child});

  final double size;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: glassColor(0.95),
        border: Border.all(color: RambaColors.cardBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _NotificationButton extends StatelessWidget {
  const _NotificationButton({required this.size, required this.onTap});

  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: notifications,
      builder: (context, _) {
        final unread = notifications.unreadCount;
        return Tooltip(
          message: 'Notifications',
          excludeFromSemantics: true,
          child: Semantics(
            button: true,
            label: unread > 0
                ? 'Notifications, $unread unread'
                : 'Notifications',
            excludeSemantics: true,
            onTap: onTap,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.selectionClick();
                onTap();
              },
              child: SizedBox(
                width: 46,
                height: 52,
                child: Center(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      _GlassCircle(
                        size: size,
                        child: Icon(
                          unread > 0
                              ? Icons.notifications_rounded
                              : Icons.notifications_none_rounded,
                          size: size * 0.5,
                          color: RambaColors.strongText,
                        ),
                      ),
                      if (unread > 0)
                        Positioned(
                          top: -2,
                          right: -2,
                          child: _CountBadge(count: unread, color: RambaColors.error),
                        ),
                    ],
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

class _ProfileButton extends StatelessWidget {
  const _ProfileButton({required this.size, required this.onTap});

  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Your profile',
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: 'Your profile',
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: 46,
            height: 52,
            child: Center(
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      RambaColors.brandGreenMid,
                      RambaColors.brandGreen,
                      RambaColors.brandGreenDeep,
                    ],
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x2A1B7A45),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  session.user?.initial ?? 'R',
                  style: rambaText(
                    size: size * 0.42,
                    color: Colors.white,
                    weight: 700,
                  ),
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
    required this.onSearch,
    required this.onFilter,
  });

  final double scale;
  final VoidCallback onSearch;
  final VoidCallback onFilter;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final h = HomeHeaderRow.heightFor(s) * 0.86;

    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Container(
        height: h,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: glassColor(0.95),
          border: Border.all(color: RambaColors.cardBorder),
          boxShadow: const [
            BoxShadow(
              color: Color(0x12000000),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                button: true,
                label: 'Search for furniture',
                excludeSemantics: true,
                onTap: onSearch,
                child: InkWell(
                  borderRadius: BorderRadius.horizontal(
                    left: Radius.circular(h / 2),
                  ),
                  onTap: onSearch,
                  child: Padding(
                    padding: EdgeInsets.only(left: 14 * s),
                    child: Row(
                      children: [
                        Icon(
                          Icons.search_rounded,
                          size: 21 * s,
                          color: RambaColors.greenText,
                        ),
                        SizedBox(width: 8 * s),
                        Expanded(
                          child: Text(
                            'Search furniture',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: rambaText(
                              size: 13 * s,
                              color: RambaColors.hint,
                              weight: 400,
                            ),
                          ),
                        ),
                      ],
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
                label: 'Filter by category',
                excludeSemantics: true,
                onTap: onFilter,
                child: InkResponse(
                  onTap: onFilter,
                  radius: 24,
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(
                      child: Icon(
                        Icons.tune_rounded,
                        size: 21 * s,
                        color: RambaColors.greenText,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The scrolling row of category chips. [selected] null means "All".
class CategoryChips extends StatefulWidget {
  const CategoryChips({
    super.key,
    required this.scale,
    required this.selected,
    required this.onSelected,
    this.edgePadding = 0,
  });

  final double scale;
  final ProductCategory? selected;
  final ValueChanged<ProductCategory?> onSelected;
  final double edgePadding;

  @override
  State<CategoryChips> createState() => _CategoryChipsState();
}

class _CategoryChipsState extends State<CategoryChips> {
  final _keys = List.generate(
    ProductCategory.values.length + 1,
    (_) => GlobalKey(),
  );

  void _select(ProductCategory? category) {
    HapticFeedback.selectionClick();
    widget.onSelected(category);
    final index = category == null ? 0 : category.index + 1;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final chipContext = _keys[index].currentContext;
      if (chipContext == null || !chipContext.mounted) return;
      Scrollable.ensureVisible(
        chipContext,
        alignment: 0.5,
        duration: motion(chipContext, const Duration(milliseconds: 280)),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.scale;
    final items = <(ProductCategory?, String, IconData)>[
      (null, 'All', Icons.grid_view_rounded),
      for (final c in ProductCategory.values) (c, c.label, c.icon),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.symmetric(horizontal: widget.edgePadding),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) SizedBox(width: 7 * s),
            _Chip(
              key: _keys[i],
              scale: s,
              label: items[i].$2,
              icon: items[i].$3,
              selected: widget.selected == items[i].$1,
              onTap: () => _select(items[i].$1),
            ),
          ],
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    super.key,
    required this.scale,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final double scale;
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final duration = motion(context, const Duration(milliseconds: 240));
    final foreground = selected ? Colors.white : const Color(0xFF232323);

    return Semantics(
      button: true,
      selected: selected,
      label: '$label category',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Center(
            child: AnimatedContainer(
              duration: duration,
              curve: Curves.easeOutCubic,
              padding: EdgeInsets.symmetric(
                horizontal: 12 * s,
                vertical: 8 * s,
              ),
              decoration: BoxDecoration(
                gradient: selected
                    ? const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          RambaColors.brandGreenMid,
                          RambaColors.brandGreen,
                        ],
                      )
                    : null,
                color: selected ? null : glassColor(0.9),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected
                      ? RambaColors.brandGreen
                      : RambaColors.cardBorder,
                ),
                boxShadow: selected
                    ? const [
                        BoxShadow(
                          color: Color(0x331B7A45),
                          blurRadius: 10,
                          offset: Offset(0, 3),
                        ),
                      ]
                    : const [],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TweenAnimationBuilder<Color?>(
                    duration: duration,
                    tween: ColorTween(
                      end: selected ? Colors.white : RambaColors.greenText,
                    ),
                    builder: (context, color, _) =>
                        Icon(icon, size: 16 * s, color: color),
                  ),
                  SizedBox(width: 6 * s),
                  AnimatedDefaultTextStyle(
                    duration: duration,
                    style: rambaText(
                      size: 11.6 * s,
                      color: foreground,
                      weight: selected ? 600 : 500,
                    ),
                    child: Text(label),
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

/// A section title with an optional "See all" link on the right.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.scale,
    required this.title,
    this.subtitle,
    this.icon,
    this.onSeeAll,
    this.edge = 14,
  });

  final double scale;
  final String title;
  final String? subtitle;
  final IconData? icon;
  final VoidCallback? onSeeAll;
  final double edge;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: edge * s),
      child: Row(
        children: [
          if (icon != null) ...[
            Container(
              width: 34 * s,
              height: 34 * s,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [RambaColors.mint, RambaColors.sand],
                ),
                borderRadius: BorderRadius.circular(12 * s),
                border: Border.all(color: RambaColors.greenTintBorder),
              ),
              child: Icon(icon, size: 19 * s, color: RambaColors.greenText),
            ),
            SizedBox(width: 10 * s),
          ],
          Expanded(
            child: Semantics(
              header: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: rambaText(
                      size: 16.5 * s,
                      color: RambaColors.strongText,
                      weight: 700,
                      letterSpacing: -0.2,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: rambaText(
                        size: 11.4 * s,
                        color: RambaColors.mutedText,
                        weight: 400,
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (onSeeAll != null)
            Semantics(
              button: true,
              label: 'See all $title',
              excludeSemantics: true,
              onTap: onSeeAll,
              child: InkWell(
                onTap: onSeeAll,
                borderRadius: BorderRadius.circular(12),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
                  child: Padding(
                    padding: EdgeInsets.only(left: 8 * s, right: 2 * s),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'See all',
                          style: rambaText(
                            size: 12.2 * s,
                            color: RambaColors.greenText,
                            weight: 600,
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 20 * s,
                          color: RambaColors.greenText,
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

/// A tab in the bottom bar.
class BottomNavItem {
  const BottomNavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
}

/// A small round number, used on the bell and the bottom bar.
class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count, required this.color});

  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: motion(context, const Duration(milliseconds: 260)),
      transitionBuilder: (child, animation) => ScaleTransition(
        scale: CurvedAnimation(parent: animation, curve: Curves.elasticOut),
        child: child,
      ),
      child: Container(
        key: ValueKey(count),
        constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: Colors.white, width: 1.5),
        ),
        child: Center(
          child: Text(
            count > 9 ? '9+' : '$count',
            style: rambaText(
              size: 9.5,
              color: Colors.white,
              weight: 700,
              height: 1.1,
            ),
          ),
        ),
      ),
    );
  }
}

/// The bottom navigation bar: Home, Browse, Favorites, Cart and Account.
class RambaBottomNav extends StatelessWidget {
  const RambaBottomNav({
    super.key,
    required this.scale,
    required this.currentIndex,
    required this.onTap,
    this.badges = const [0, 0, 0, 0, 0],
  });

  final double scale;
  final int currentIndex;
  final ValueChanged<int> onTap;

  /// A count to show on each tab (0 shows nothing).
  final List<int> badges;

  static const items = [
    BottomNavItem(
      label: 'Home',
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
    ),
    BottomNavItem(
      label: 'Categories',
      icon: Icons.grid_view_outlined,
      activeIcon: Icons.grid_view_rounded,
    ),
    BottomNavItem(
      label: 'Favorites',
      icon: Icons.favorite_border_rounded,
      activeIcon: Icons.favorite_rounded,
    ),
    BottomNavItem(
      label: 'Cart',
      icon: Icons.shopping_bag_outlined,
      activeIcon: Icons.shopping_bag_rounded,
    ),
    BottomNavItem(
      label: 'Account',
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final s = scale;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          decoration: BoxDecoration(
            color: glassColor(0.94),
            border: const Border(
              top: BorderSide(color: RambaColors.cardBorder),
            ),
          ),
          padding: EdgeInsets.only(bottom: bottomInset),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: _NavButton(
                    scale: s,
                    item: items[i],
                    selected: i == currentIndex,
                    badge: badges[i],
                    onTap: () => onTap(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.scale,
    required this.item,
    required this.selected,
    required this.badge,
    required this.onTap,
  });

  final double scale;
  final BottomNavItem item;
  final bool selected;
  final int badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = scale.clamp(1.0, 1.15);
    final color = selected ? RambaColors.greenText : const Color(0xFF4A4A4A);
    final duration = motion(context, const Duration(milliseconds: 220));

    return Semantics(
      button: true,
      selected: selected,
      label: badge > 0 ? '${item.label}, $badge' : item.label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkResponse(
        onTap: () {
          if (!selected) HapticFeedback.selectionClick();
          onTap();
        },
        radius: 36,
        containedInkWell: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: 58 * s),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    AnimatedContainer(
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      padding: EdgeInsets.symmetric(
                        horizontal: 14 * s,
                        vertical: 3 * s,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? RambaColors.mint.withValues(alpha: 0.9)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: AnimatedScale(
                        scale: selected ? 1.06 : 1,
                        duration: duration,
                        curve: Curves.easeOutBack,
                        child: Icon(
                          selected ? item.activeIcon : item.icon,
                          size: 24 * s,
                          color: color,
                        ),
                      ),
                    ),
                    if (badge > 0)
                      Positioned(
                        top: -3,
                        right: 4,
                        child: _CountBadge(
                          count: badge,
                          color: RambaColors.brandGreen,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                AnimatedDefaultTextStyle(
                  duration: duration,
                  style: rambaText(
                    size: 10.8 * s,
                    color: color,
                    weight: selected ? 700 : 500,
                  ),
                  child: Text(item.label, maxLines: 1),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
