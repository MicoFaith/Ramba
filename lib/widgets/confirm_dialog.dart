import 'package:material_ui/material_ui.dart';

import '../theme/ramba_theme.dart';

/// Asks a yes/no question before something that cannot be undone.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String body,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: RambaColors.authBackground,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(
        title,
        style: rambaText(size: 18, color: RambaColors.strongText, weight: 700),
      ),
      content: Text(
        body,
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
            'Not now',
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
            confirmLabel,
            style: rambaText(
              size: 14,
              color: destructive ? RambaColors.error : RambaColors.greenText,
              weight: 600,
            ),
          ),
        ),
      ],
    ),
  );
  return result ?? false;
}
