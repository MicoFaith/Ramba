import '../models/auth_destination.dart';
import '../state/session.dart';
import 'api_client.dart';
import 'session_store.dart';

/// Accounts: sign up, log in with a password and a code, reset a password.
///
/// Every `start...` method makes the server send a 6-digit code to the person.
/// [verifyCode] then finishes the step. For login and signup that also puts
/// the person in [session].
abstract class AuthService {
  /// A hint for developers on the code screen (the code itself while no SMS or
  /// email provider is connected). Null in production.
  String? get codeHint;

  /// Creates the account and sends a code to confirm it. Throws [ApiException]
  /// with a plain message, for example when the account already exists.
  Future<void> startSignup({
    required String name,
    required AuthDestination to,
    required String password,
  });

  /// Checks the password and sends a code. Throws [ApiException] when the
  /// email, number or password is wrong.
  Future<void> startLogin({
    required AuthDestination to,
    required String password,
  });

  /// Sends a reset code. Says nothing about whether the account exists.
  Future<void> startPasswordReset(AuthDestination to);

  Future<void> resendCode(AuthDestination to, OtpPurpose purpose);

  /// True when the code was right. False when it was wrong. Throws
  /// [ApiException] when the code expired or too many were tried.
  Future<bool> verifyCode(
    AuthDestination to,
    OtpPurpose purpose,
    String code,
  );

  /// Sets a new password after the reset code was verified.
  Future<void> resetPassword(AuthDestination to, String newPassword);

  /// Brings back the saved login when the app opens. True if still logged in.
  Future<bool> restoreSession();

  /// Ends this login on the server and on this phone.
  Future<void> logout();
}

String _purposeName(OtpPurpose purpose) => switch (purpose) {
      OtpPurpose.login => 'login',
      OtpPurpose.signup => 'signup',
      OtpPurpose.resetPassword => 'reset',
    };

/// Talks to the Ramba backend.
class HttpAuthService implements AuthService {
  HttpAuthService({this.client});

  final ApiClient? client;
  ApiClient get _api => client ?? apiClient;

  String? _devCode;
  final Map<String, String> _resetTokens = {};

  @override
  String? get codeHint =>
      _devCode == null ? null : 'Test mode: your code is $_devCode';

  void _rememberCode(Map<String, dynamic> answer) {
    _devCode = answer['devCode'] as String?;
  }

  @override
  Future<void> startSignup({
    required String name,
    required AuthDestination to,
    required String password,
  }) async {
    _rememberCode(
      await _api.send('POST', '/api/auth/signup', body: {
        'name': name.trim(),
        'identifier': to.value,
        'password': password,
      }),
    );
  }

  @override
  Future<void> startLogin({
    required AuthDestination to,
    required String password,
  }) async {
    _rememberCode(
      await _api.send('POST', '/api/auth/login', body: {
        'identifier': to.value,
        'password': password,
      }),
    );
  }

  @override
  Future<void> startPasswordReset(AuthDestination to) async {
    _rememberCode(
      await _api.send('POST', '/api/auth/forgot', body: {
        'identifier': to.value,
      }),
    );
  }

  @override
  Future<void> resendCode(AuthDestination to, OtpPurpose purpose) async {
    _rememberCode(
      await _api.send('POST', '/api/auth/resend', body: {
        'identifier': to.value,
        'purpose': _purposeName(purpose),
      }),
    );
  }

  @override
  Future<bool> verifyCode(
    AuthDestination to,
    OtpPurpose purpose,
    String code,
  ) async {
    final Map<String, dynamic> answer;
    try {
      answer = await _api.send('POST', '/api/auth/verify', body: {
        'identifier': to.value,
        'purpose': _purposeName(purpose),
        'code': code,
      });
    } on ApiException catch (e) {
      if (e.code == 'wrong_code') return false;
      rethrow;
    }

    if (purpose == OtpPurpose.resetPassword) {
      _resetTokens[to.value] = answer['resetToken'] as String;
      return true;
    }
    final token = answer['token'] as String;
    final user = AccountUser.fromJson(answer['user'] as Map<String, dynamic>);
    await sessionStore.write(token);
    session.signIn(token, user);
    return true;
  }

  @override
  Future<void> resetPassword(AuthDestination to, String newPassword) async {
    final token = _resetTokens[to.value];
    if (token == null) {
      throw const ApiException('Your reset expired. Start again.');
    }
    await _api.send('POST', '/api/auth/reset', body: {
      'resetToken': token,
      'password': newPassword,
    });
    _resetTokens.remove(to.value);
  }

  @override
  Future<bool> restoreSession() async {
    final token = await sessionStore.read();
    if (token == null) return false;
    try {
      final answer = await _api.send(
        'GET',
        '/api/me',
        tokenOverride: token,
        timeout: const Duration(seconds: 8),
      );
      session.signIn(
        token,
        AccountUser.fromJson(answer['user'] as Map<String, dynamic>),
      );
      return true;
    } on ApiException catch (e) {
      // Only forget the login when the server says it is no longer valid.
      // If we simply could not reach it, keep it for the next launch.
      if (e.status == 401) await sessionStore.clear();
      return false;
    }
  }

  @override
  Future<void> logout() async {
    try {
      await _api.send('POST', '/api/auth/logout', signedIn: true, timeout: const Duration(seconds: 5));
    } on ApiException {
      // Logging out on this phone matters more than telling the server.
    }
    await sessionStore.clear();
    session.signOut();
  }
}

/// Stand-in with no server. It accepts the code [demoCode] for everyone, so
/// the screens can be tried end to end, and is what the tests use.
class DemoAuthService implements AuthService {
  static const demoCode = '123456';

  String? _signupName;

  @override
  String? get codeHint => 'Demo mode: use $demoCode';

  @override
  Future<void> startSignup({
    required String name,
    required AuthDestination to,
    required String password,
  }) async {
    _signupName = name.trim();
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }

  @override
  Future<void> startLogin({
    required AuthDestination to,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }

  @override
  Future<void> startPasswordReset(AuthDestination to) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }

  @override
  Future<void> resendCode(AuthDestination to, OtpPurpose purpose) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }

  @override
  Future<bool> verifyCode(
    AuthDestination to,
    OtpPurpose purpose,
    String code,
  ) async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (code != demoCode) return false;
    if (purpose != OtpPurpose.resetPassword) {
      session.signIn(
        'demo-token',
        AccountUser(
          id: 'demo',
          name: purpose == OtpPurpose.signup && _signupName != null
              ? _signupName!
              : 'Faith Mico',
          email: to.isEmail ? to.value : null,
          phone: to.isEmail ? null : to.value,
        ),
      );
    }
    return true;
  }

  @override
  Future<void> resetPassword(AuthDestination to, String newPassword) async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
  }

  @override
  Future<bool> restoreSession() async => session.signedIn;

  @override
  Future<void> logout() async {
    await sessionStore.clear();
    session.signOut();
  }
}

/// The service the screens use. [main] installs the real one.
AuthService authService = DemoAuthService();
