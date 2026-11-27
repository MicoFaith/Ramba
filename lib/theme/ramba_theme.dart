import 'package:material_ui/material_ui.dart';

/// Ramba colours, sampled from the approved designs.
class RambaColors {
  RambaColors._();

  // Splash screen
  static const splashBackground = Color(0xFFD2CECE);
  static const splashGreen = Color(0xFF2C793E);

  // Login screen
  static const authBackground = Color(0xFFE5E5E5);
  static const brandGreen = Color(0xFF268243);
  static const fieldBorder = Color(0xFFD8D8D8);
  static const divider = Color(0xFFDADADA);

  // Feedback
  static const error = Color(0xFFC0392B);

  // Text
  static const title = Color(0xFF2C2C2C);
  static const label = Color(0xFF3E3E3E);
  static const body = Color(0xFF5A5A5A);
  static const tagline = Color(0xFF505050);
  static const placeholder = Color(0xFF929292);
  static const icon = Color(0xFF666666);

  // Home and shopping screens. Small text uses the deeper green and the
  // darker greys so it stays readable (contrast of at least 4.5:1).
  static const greenText = Color(0xFF1F652D);
  static const strongText = Color(0xFF111111);
  static const mutedText = Color(0xFF666666);
  static const hint = Color(0xFF6B6B6B);
  static const cardBorder = Color(0xFFDBDBDB);
  static const chipBorder = Color(0xFFD3D3D3);
  static const surfaceRaised = Color(0xFFEBEBEB);
  static const greenTint = Color(0xFFDCE5DC);
  static const greenTintBorder = Color(0xFFCBD6CB);

  // Login artwork (shopping bag and waves)
  static const bagLine = Color(0xFFD1CCC7);
  static const waveLine = Color(0xFFD5D2CD);
}

/// Font families bundled with the app.
class RambaFonts {
  RambaFonts._();

  /// Interface text.
  static const inter = 'Inter';
}

/// Builds a text style for a bundled variable font at an exact weight.
TextStyle rambaText({
  String family = RambaFonts.inter,
  required double size,
  required Color color,
  double weight = 400,
  double? height,
  double letterSpacing = 0,
}) {
  final index = (weight / 100).round().clamp(1, 9) - 1;
  return TextStyle(
    fontFamily: family,
    fontSize: size,
    fontWeight: FontWeight.values[index],
    fontVariations: [FontVariation('wght', weight)],
    color: color,
    height: height,
    letterSpacing: letterSpacing,
  );
}

ThemeData buildRambaTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: RambaColors.brandGreen,
    primary: RambaColors.brandGreen,
    brightness: Brightness.light,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: RambaFonts.inter,
    scaffoldBackgroundColor: RambaColors.authBackground,
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFF1E2A21),
      insetPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      contentTextStyle: rambaText(
        size: 13.5,
        color: Colors.white,
        weight: 500,
      ),
    ),
  );
}
