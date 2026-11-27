import 'package:material_ui/material_ui.dart';

/// Formats an amount as "FRW 120,000".
String formatFrw(int amount) {
  final digits = amount.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return 'FRW $buffer';
}

/// Animation length that respects the "reduce motion" accessibility setting.
Duration motion(BuildContext context, Duration duration) {
  return MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}

/// The text scale chosen in the phone's settings, limited so layouts that
/// have to reserve space stay sensible.
double textScaleOf(BuildContext context) {
  return MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// For example 27 Nov 2026.
String formatDate(DateTime date) =>
    '${date.day} ${_months[date.month - 1]} ${date.year}';

/// For example 27 Nov 2026, 14:05.
String formatDateTime(DateTime date) {
  final hh = date.hour.toString().padLeft(2, '0');
  final mm = date.minute.toString().padLeft(2, '0');
  return '${formatDate(date)}, $hh:$mm';
}
