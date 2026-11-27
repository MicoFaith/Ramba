/// How a person signs in: with an email address or a phone number.
enum ContactMethod { email, phone }

/// Why a verification code is being sent.
enum OtpPurpose { login, signup, resetPassword }

/// Where a verification code is sent: an email address or a phone number.
class AuthDestination {
  const AuthDestination._(this.method, this.value);

  /// Builds an email destination. The address is trimmed and lower-cased.
  factory AuthDestination.email(String email) =>
      AuthDestination._(ContactMethod.email, email.trim().toLowerCase());

  /// Builds a Rwanda phone destination from the digits typed after +250. A
  /// leading 0 is dropped, so 0788123456 and 788123456 are the same number.
  factory AuthDestination.phone(String digits) {
    final clean = digits.replaceAll(RegExp(r'\D'), '');
    final national = clean.startsWith('0') ? clean.substring(1) : clean;
    return AuthDestination._(ContactMethod.phone, '+250$national');
  }

  final ContactMethod method;

  /// The normalised email address, or the phone number with +250.
  final String value;

  bool get isEmail => method == ContactMethod.email;

  /// Short name used in sentences: "email" or "phone number".
  String get noun => isEmail ? 'email' : 'phone number';

  /// The value with the middle hidden, for example `fa***@gmail.com` or
  /// `+250 78• ••• •67`.
  String get masked {
    if (isEmail) {
      final at = value.indexOf('@');
      if (at < 1) return value;
      final local = value.substring(0, at);
      final visible = local.length <= 2 ? 1 : 2;
      return '${local.substring(0, visible)}***${value.substring(at)}';
    }
    final digits = value.substring(4);
    if (digits.length < 9) return value;
    return '+250 ${digits.substring(0, 2)}• ••• •${digits.substring(7)}';
  }
}
