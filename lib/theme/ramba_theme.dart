import 'package:material_ui/material_ui.dart';

/// Ramba storefront colours: deep forest green, warm ivory, soft mint and
/// bronze accents. Built for a premium marketplace feel without looking grey
/// or cluttered.
class RambaColors {
  RambaColors._();

  // Splash / auth
  static const splashBackground = Color(0xFFE9E4DB);
  static const splashGreen = Color(0xFF156B3C);
  static const authBackground = Color(0xFFF4F1EB);

  // Brand
  static const brandGreen = Color(0xFF156B3C);
  static const brandGreenDeep = Color(0xFF0B4A28);
  static const brandGreenMid = Color(0xFF2A8554);
  static const brandGreenSoft = Color(0xFFE8F4EC);

  // Supporting palette
  static const sand = Color(0xFFF2E8D8);
  static const sandDeep = Color(0xFFDCC9A8);
  static const mint = Color(0xFFD5EBDF);
  static const mintDeep = Color(0xFFA9D4BB);
  static const skySage = Color(0xFFDEEBE4);
  static const warmBronze = Color(0xFFB08A4F);
  static const ink = Color(0xFF121714);
  static const ivory = Color(0xFFFFFCF7);
  static const fog = Color(0xFFF6F3ED);

  // Borders / fields
  static const fieldBorder = Color(0xFFD9D1C4);
  static const divider = Color(0xFFE7E0D5);
  static const cardBorder = Color(0xFFE3DBD0);
  static const chipBorder = Color(0xFFD7CFC2);
  static const surfaceRaised = Color(0xFFF7F3EC);
  static const greenTint = Color(0xFFE8F4EC);
  static const greenTintBorder = Color(0xFFC3DEC9);
  static const cardFill = Color(0xFFFFFCF7);

  // Feedback
  static const error = Color(0xFFB83224);
  static const success = Color(0xFF156B3C);
  static const warning = Color(0xFF9A6B1F);

  // Text
  static const title = Color(0xFF121714);
  static const label = Color(0xFF2F342F);
  static const body = Color(0xFF555C56);
  static const tagline = Color(0xFF555C56);
  static const placeholder = Color(0xFF8A847A);
  static const icon = Color(0xFF66706A);
  static const greenText = Color(0xFF115533);
  static const strongText = Color(0xFF121714);
  static const mutedText = Color(0xFF66706A);
  static const hint = Color(0xFF7A746A);

  // Login artwork
  static const bagLine = Color(0xFFD5CBBF);
  static const waveLine = Color(0xFFD6CEC3);
}

/// Shared radii, shadows and spacing for the storefront.
class RambaSpace {
  RambaSpace._();

  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;

  static const radiusSm = 12.0;
  static const radiusMd = 16.0;
  static const radiusLg = 22.0;
  static const radiusXl = 28.0;

  static const cardShadow = [
    BoxShadow(
      color: Color(0x12000000),
      blurRadius: 18,
      offset: Offset(0, 6),
    ),
  ];

  static const softShadow = [
    BoxShadow(
      color: Color(0x10000000),
      blurRadius: 12,
      offset: Offset(0, 4),
    ),
  ];
}

/// Font families bundled with the app.
class RambaFonts {
  RambaFonts._();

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
    scaffoldBackgroundColor: RambaColors.fog,
    splashFactory: InkSparkle.splashFactory,
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: RambaColors.ink,
      insetPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(RambaSpace.radiusMd),
      ),
      contentTextStyle: rambaText(
        size: 13.5,
        color: Colors.white,
        weight: 500,
      ),
    ),
  );
}
