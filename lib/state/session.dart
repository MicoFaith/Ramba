import 'package:flutter/foundation.dart';

/// An organisation account (school, church, charity...). Only verified ones can
/// claim donated items.
class OrgInfo {
  const OrgInfo({required this.name, required this.kind, required this.verified});

  final String name;
  final String kind;
  final bool verified;

  factory OrgInfo.fromJson(Map<String, dynamic> json) => OrgInfo(
        name: json['name'] as String,
        kind: json['kind'] as String? ?? 'other',
        verified: json['status'] == 'verified',
      );
}

/// The person who is logged in.
class AccountUser {
  const AccountUser({
    required this.id,
    required this.name,
    this.email,
    this.phone,
    this.payoutPhone,
    this.org,
    this.address,
  });

  final String id;
  final String name;
  final String? email;

  /// With the country code, for example `+250788123456`.
  final String? phone;

  /// Where the person's selling money is sent (an MTN number).
  final String? payoutPhone;

  /// Set when the account is registered as an organisation.
  final OrgInfo? org;

  /// The last delivery address they used, to fill in next time.
  final String? address;

  bool get isVerifiedOrg => org?.verified ?? false;

  AccountUser copyWith({String? payoutPhone, OrgInfo? org, String? address}) => AccountUser(
        id: id,
        name: name,
        email: email,
        phone: phone,
        payoutPhone: payoutPhone ?? this.payoutPhone,
        org: org ?? this.org,
        address: address ?? this.address,
      );

  factory AccountUser.fromJson(Map<String, dynamic> json) => AccountUser(
        id: json['id'] as String,
        name: json['name'] as String,
        email: json['email'] as String?,
        phone: json['phone'] as String?,
        payoutPhone: json['payoutPhone'] as String?,
        org: json['org'] == null
            ? null
            : OrgInfo.fromJson(json['org'] as Map<String, dynamic>),
        address: json['address'] as String?,
      );

  /// First letter of the name, for the round profile picture.
  String get initial {
    final trimmed = name.trim();
    return trimmed.isEmpty ? '?' : trimmed.substring(0, 1).toUpperCase();
  }

  String get firstName {
    final trimmed = name.trim();
    final space = trimmed.indexOf(' ');
    return space < 0 ? trimmed : trimmed.substring(0, space);
  }

  /// The phone number or email they signed up with.
  String get contact => email ?? phone ?? '';

  /// The phone digits after +250 (what the checkout field expects), or ''.
  String get phoneDigits {
    final value = phone;
    if (value == null) return '';
    return value.startsWith('+250') ? value.substring(4) : value;
  }
}

/// Who is logged in and the key that proves it to the server.
class AppSession extends ChangeNotifier {
  String? _token;
  AccountUser? _user;

  String? get token => _token;
  AccountUser? get user => _user;
  bool get signedIn => _token != null && _user != null;

  void signIn(String token, AccountUser user) {
    _token = token;
    _user = user;
    notifyListeners();
  }

  /// Replaces the person's details, for example after registering an organisation.
  void updateUser(AccountUser user) {
    _user = user;
    notifyListeners();
  }

  void signOut() {
    _token = null;
    _user = null;
    notifyListeners();
  }
}

final AppSession session = AppSession();

/// Raised when the server says the login is no longer valid (for example it
/// expired). The app listens and sends the person back to the login screen.
final ValueNotifier<int> sessionExpired = ValueNotifier<int>(0);
