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
      padding: EdgeInsets.fromLTRB(16 * s, 18 * s, 16 * s, 12 * s),
      child: Semantics(
        header: true,
        child: Text(
          title,
          style: rambaText(
            size: 26 * s,
            color: RambaColors.strongText,
            weight: 800,
            letterSpacing: -0.5,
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
              Container(
                width: 84 * s,
                height: 84 * s,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [RambaColors.mint, RambaColors.sand],
                  ),
                  border: Border.all(color: RambaColors.cardBorder),
                ),
                child: Icon(
                  icon,
                  size: 36 * s,
                  color: RambaColors.greenText,
                ),
              ),
              SizedBox(height: 18 * s),
              Text(
                title,
                textAlign: TextAlign.center,
                style: rambaText(
                  size: 18 * s,
                  color: RambaColors.strongText,
                  weight: 700,
                  letterSpacing: -0.2,
                ),
              ),
              SizedBox(height: 8 * s),
              Text(
                message,
                textAlign: TextAlign.center,
                style: rambaText(
                  size: 13.2 * s,
                  color: RambaColors.mutedText,
                  weight: 400,
                  height: 1.45,
                ),
              ),
              if (child != null) ...[SizedBox(height: 20 * s), child!],
            ],
          ),
        ),
      ),
    );
  }
}
