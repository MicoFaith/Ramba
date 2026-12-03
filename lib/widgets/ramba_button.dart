import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/ramba_theme.dart';

/// The main button used on the shopping screens. [secondary] gives a white
/// button with a green outline. At least 52 pixels tall.
class RambaButton extends StatelessWidget {
  const RambaButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.secondary = false,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool secondary;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final foreground = secondary ? RambaColors.greenText : Colors.white;
    final enabled = onTap != null && !loading;

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      onTap: enabled ? onTap : null,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: onTap == null ? 0.5 : 1,
        child: Material(
          color: Colors.transparent,
          elevation: 0,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: enabled
                ? () {
                    HapticFeedback.lightImpact();
                    onTap!();
                  }
                : null,
            child: Container(
              constraints: const BoxConstraints(minHeight: 52),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: secondary
                    ? null
                    : const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          RambaColors.brandGreenMid,
                          RambaColors.brandGreen,
                          RambaColors.brandGreenDeep,
                        ],
                      ),
                color: secondary ? RambaColors.cardFill : null,
                border: secondary
                    ? Border.all(color: RambaColors.brandGreen, width: 1.5)
                    : null,
                boxShadow: secondary
                    ? null
                    : const [
                        BoxShadow(
                          color: Color(0x331B7A45),
                          blurRadius: 14,
                          offset: Offset(0, 5),
                        ),
                      ],
              ),
              child: Center(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: loading
                      ? SizedBox(
                          key: const ValueKey('loading'),
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: foreground,
                          ),
                        )
                      : Row(
                          key: const ValueKey('label'),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (icon != null) ...[
                              Icon(icon, size: 20, color: foreground),
                              const SizedBox(width: 8),
                            ],
                            Flexible(
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: rambaText(
                                  size: 15.5,
                                  color: foreground,
                                  weight: 600,
                                ),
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
    );
  }
}
