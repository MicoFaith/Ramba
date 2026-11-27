import 'package:material_ui/material_ui.dart';

import '../theme/ramba_theme.dart';

/// Page title used at the top of the Categories, Favorites and Profile tabs.
class TabHeader extends StatelessWidget {
  const TabHeader({super.key, required this.title, required this.scale});

  final String title;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Padding(
      padding: EdgeInsets.fromLTRB(16 * s, 18 * s, 16 * s, 10 * s),
      child: Semantics(
        header: true,
        child: Text(
          title,
          style: rambaText(
            size: 22 * s,
            color: RambaColors.strongText,
            weight: 700,
            letterSpacing: -0.3,
          ),
        ),
      ),
    );
  }
}

/// A friendly message with an icon, shown when a tab has nothing to display.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.scale,
    required this.icon,
    required this.title,
    required this.message,
    this.child,
  });

  final double scale;
  final IconData icon;
  final String title;
  final String message;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 32 * s),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 54 * s,
                color: RambaColors.greenText.withValues(alpha: 0.6),
              ),
              SizedBox(height: 14 * s),
              Text(
                title,
                textAlign: TextAlign.center,
                style: rambaText(
                  size: 16 * s,
                  color: RambaColors.strongText,
                  weight: 700,
                ),
              ),
              SizedBox(height: 6 * s),
              Text(
                message,
                textAlign: TextAlign.center,
                style: rambaText(
                  size: 12.6 * s,
                  color: RambaColors.mutedText,
                  weight: 400,
                  height: 1.4,
                ),
              ),
              if (child != null) ...[SizedBox(height: 18 * s), child!],
            ],
          ),
        ),
      ),
    );
  }
}
