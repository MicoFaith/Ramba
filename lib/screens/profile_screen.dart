import 'package:material_ui/material_ui.dart';

import '../navigation/ramba_route.dart';
import '../services/auth_service.dart';
import '../state/cart.dart';
import '../state/favorites.dart';
import '../state/listings.dart';
import '../state/notifications.dart';
import '../state/recent.dart';
import '../state/session.dart';
import '../theme/ramba_theme.dart';
import '../utils/layout.dart';
import '../widgets/shop_page.dart';
import '../widgets/tab_header.dart';
import 'notifications_screen.dart';
import 'orders_screen.dart';
import 'org_register_screen.dart';
import 'sell_screen.dart';

/// Opened from the profile picture on the home screen: who is logged in,
/// their orders, and a way to log out.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  static Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: RambaColors.authBackground,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'Log out?',
          style: rambaText(size: 18, color: RambaColors.strongText, weight: 700),
        ),
        content: Text(
          'You will need to log in again to see your account.',
          style: rambaText(
            size: 14,
            color: RambaColors.mutedText,
            weight: 400,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              'Cancel',
              style: rambaText(
                size: 14,
                color: RambaColors.mutedText,
                weight: 600,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              'Log out',
              style: rambaText(
                size: 14,
                color: RambaColors.error,
                weight: 600,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await authService.logout();
    favorites.clear();
    cart.clear();
    recentlyViewed.clear();
    listings.reset();
    notifications.reset();
    if (!context.mounted) return;
    // AuthGate rebuilds to LoginScreen when [session] is signed out.
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return ShopPage(
      title: 'Profile',
      builder: (context, s, width) => ProfileContent(scale: s),
    );
  }
}

/// The Account tab at the bottom of the app.
class AccountTab extends StatelessWidget {
  const AccountTab({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final s = shopScale(constraints.maxWidth);
        return SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TabHeader(title: 'Account', scale: s),
              Expanded(child: ProfileContent(scale: s)),
            ],
          ),
        );
      },
    );
  }
}

/// Who is logged in and the places they can go from here.
class ProfileContent extends StatelessWidget {
  const ProfileContent({super.key, required this.scale});

  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return ListenableBuilder(
      listenable: Listenable.merge([session, notifications]),
      builder: (context, _) {
        final user = session.user;
        final org = user?.org;
        final unread = notifications.unreadCount;
        return ListView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(14 * s, 4 * s, 14 * s, 24 * s),
          children: [
            GlassCard(
              padding: EdgeInsets.all(18 * s),
              child: Row(
                children: [
                  Container(
                    width: 60 * s,
                    height: 60 * s,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        RambaColors.brandGreenMid,
                        RambaColors.brandGreen,
                        RambaColors.brandGreenDeep,
                      ],
                    ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      user?.initial ?? '?',
                      style: rambaText(
                        size: 26 * s,
                        color: Colors.white,
                        weight: 700,
                      ),
                    ),
                  ),
                  SizedBox(width: 14 * s),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name ?? 'Your account',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: rambaText(
                            size: 16 * s,
                            color: RambaColors.strongText,
                            weight: 600,
                          ),
                        ),
                        SizedBox(height: 2 * s),
                        Text(
                          user?.contact ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: rambaText(
                            size: 12.4 * s,
                            color: RambaColors.mutedText,
                            weight: 400,
                          ),
                        ),
                        if (user?.isVerifiedOrg ?? false) ...[
                          SizedBox(height: 6 * s),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.verified_rounded,
                                size: 14 * s,
                                color: RambaColors.greenText,
                              ),
                              SizedBox(width: 4 * s),
                              Text(
                                'Verified organisation',
                                style: rambaText(
                                  size: 11.4 * s,
                                  color: RambaColors.greenText,
                                  weight: 600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            _GroupTitle('Shopping', scale: s),
            _ProfileRow(
              icon: Icons.receipt_long_outlined,
              label: 'My orders',
              subtitle: 'Track, receive and rate',
              color: RambaColors.strongText,
              scale: s,
              showChevron: true,
              onTap: () => Navigator.of(context).push(
                rambaRoute<void>(const OrdersScreen()),
              ),
            ),
            SizedBox(height: 10 * s),
            _ProfileRow(
              icon: Icons.notifications_none_rounded,
              label: 'Notifications',
              subtitle: unread > 0 ? '$unread new' : 'Order updates',
              color: RambaColors.strongText,
              scale: s,
              showChevron: true,
              onTap: () => Navigator.of(context).push(
                rambaRoute<void>(const NotificationsScreen()),
              ),
            ),
            if ((user?.address ?? '').isNotEmpty) ...[
              SizedBox(height: 10 * s),
              _ProfileRow(
                icon: Icons.location_on_outlined,
                label: 'Delivery address',
                subtitle: user!.address,
                color: RambaColors.strongText,
                scale: s,
                onTap: () {},
              ),
            ],
            _GroupTitle('Selling and giving', scale: s),
            _ProfileRow(
              icon: Icons.sell_outlined,
              label: 'Sell, rent or donate',
              subtitle: 'Post an item and see yours',
              color: RambaColors.strongText,
              scale: s,
              showChevron: true,
              onTap: () => Navigator.of(context).push(
                rambaRoute<void>(const SellScreen()),
              ),
            ),
            SizedBox(height: 10 * s),
            _ProfileRow(
              icon: Icons.apartment_rounded,
              label: org == null
                  ? 'Register my organisation'
                  : org.verified
                      ? '${org.name} (approved)'
                      : '${org.name} (waiting for approval)',
              subtitle: org == null ? 'Schools and charities can claim free items' : null,
              color: RambaColors.strongText,
              scale: s,
              showChevron: org == null,
              onTap: () {
                if (org == null) {
                  Navigator.of(context).push(
                    rambaRoute<void>(const OrgRegisterScreen()),
                  );
                }
              },
            ),
            SizedBox(height: 18 * s),
            _ProfileRow(
              icon: Icons.logout_rounded,
              label: 'Log out',
              color: RambaColors.error,
              scale: s,
              onTap: () => ProfileScreen._confirmLogout(context),
            ),
          ],
        );
      },
    );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.text, {required this.scale});

  final String text;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(4 * scale, 18 * scale, 0, 8 * scale),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: rambaText(
            size: 12.4 * scale,
            color: RambaColors.mutedText,
            weight: 700,
            letterSpacing: 0.3,
          ),
        ),
      ),
    );
  }
}
class _ProfileRow extends StatelessWidget {
  const _ProfileRow({
    required this.icon,
    required this.label,
    required this.color,
    required this.scale,
    required this.onTap,
    this.showChevron = false,
    this.subtitle,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final Color color;
  final double scale;
  final VoidCallback onTap;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: label,
      onTap: onTap,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: GlassCard(
            padding: EdgeInsets.symmetric(horizontal: 16 * s, vertical: 14 * s),
            child: Row(
              children: [
                Icon(icon, size: 22 * s, color: color),
                SizedBox(width: 12 * s),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style:
                            rambaText(size: 14.5 * s, color: color, weight: 600),
                      ),
                      if (subtitle != null) ...[
                        SizedBox(height: 2 * s),
                        Text(
                          subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: rambaText(
                            size: 11.8 * s,
                            color: RambaColors.mutedText,
                            weight: 400,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (showChevron)
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 22 * s,
                    color: RambaColors.placeholder,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
