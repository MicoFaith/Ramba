/// Input checks for the auth forms. Each returns an error message, or null
/// when the value is fine. Messages are short because they appear beside the
/// field label.
class Validators {
  Validators._();

  static const int minPasswordLength = 8;

  static String? name(String value) {
    return value.trim().length < 2 ? 'Enter your full name' : null;
  }

  static String? email(String value) {
    final text = value.trim();
    if (text.isEmpty) return 'Enter your email';
    final valid = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(text);
    return valid ? null : 'Enter a valid email';
  }

  /// [digits] is what was typed after the +250 prefix.
  static String? phone(String digits) {
    final clean = digits.replaceAll(RegExp(r'\D'), '');
    if (clean.isEmpty) return 'Enter your phone number';
    final national = clean.startsWith('0') ? clean.substring(1) : clean;
    return national.length == 9 ? null : 'Enter a valid phone number';
  }

  /// Used on login, where any non-empty password can be tried.
  static String? passwordPresent(String value) {
    return value.isEmpty ? 'Enter your password' : null;
  }

  /// Used when choosing a new password.
  static String? newPassword(String value) {
    if (value.isEmpty) return 'Create a password';
    return value.length < minPasswordLength
        ? 'Use at least $minPasswordLength characters'
        : null;
  }

  static String? passwordsMatch(String password, String confirm) {
    if (confirm.isEmpty) return 'Confirm your password';
    return password == confirm ? null : 'Passwords do not match';
  }
}
