import '../widgets/auth_widgets.dart' show AuthMetrics;

/// Home design width in pixels, used to scale the shopping screens.
const double kHomeDesignWidth = 323;

/// Scale for the shopping screens: 1.0 on a 323 pixel wide phone, capped so
/// tablets and browsers do not get huge text.
double shopScale(double availableWidth) {
  final width = availableWidth < AuthMetrics.maxWidth
      ? availableWidth
      : AuthMetrics.maxWidth;
  return width / kHomeDesignWidth;
}
