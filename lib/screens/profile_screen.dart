import 'package:material_ui/material_ui.dart';

import '../navigation/ramba_route.dart';
import '../services/auth_service.dart';
import '../state/cart.dart';
import '../state/favorites.dart';
import '../state/notifications.dart';
import '../state/session.dart';
import '../theme/ramba_theme.dart';
import '../widgets/shop_page.dart';
import 'login_screen.dart';
import 'orders_screen.dart';

/// Opened from the profile picture on the home screen: who is logged in,
/// their orders, and a way to log out.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _confirmLogout(BuildContext context) async {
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
    notifications.reset();
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      rambaRoute<void>(const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ShopPage(
      title: 'Profile',
      builder: (context, s, width) => ListView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(14 * s, 8 * s, 14 * s, 24 * s),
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
                      colors: [Color(0xFF3E9A5A), Color(0xFF1F6B36)],
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    session.user?.initial ?? '?',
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
                        session.user?.name ?? 'Your account',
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
                        session.user?.contact ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: rambaText(
                          size: 12.4 * s,
                          color: RambaColors.mutedText,
                          weight: 400,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 14 * s),
          _ProfileRow(
            icon: Icons.receipt_long_outlined,
            label: 'My orders',
            color: RambaColors.strongText,
            scale: s,
            showChevron: true,
            onTap: () => Navigator.of(context).push(
              rambaRoute<void>(const OrdersScreen()),
            ),
          ),
          SizedBox(height: 10 * s),
          _ProfileRow(
            icon: Icons.logout_rounded,
            label: 'Log out',
            color: RambaColors.error,
            scale: s,
            onTap: () => _confirmLogout(context),
          ),
        ],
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
  });

  final IconData icon;
  final String label;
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
                  child: Text(
                    label,
                    style: rambaText(size: 14.5 * s, color: color, weight: 600),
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
