import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Remembers the login key between app launches.
abstract class SessionStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

/// Keeps it only until the app closes. Used in tests.
class MemorySessionStore implements SessionStore {
  String? _token;

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> write(String token) async => _token = token;

  @override
  Future<void> clear() async => _token = null;
}

/// Keeps it in the phone's secure storage (Keychain on iPhone, Keystore on
/// Android).
class SecureSessionStore implements SessionStore {
  static const _key = 'ramba_session_token';
  final _storage = const FlutterSecureStorage();

  @override
  Future<String?> read() async {
    try {
      return await _storage.read(key: _key);
    } catch (_) {
      return null; // unreadable storage means "not logged in"
    }
  }

  @override
  Future<void> write(String token) async {
    try {
      await _storage.write(key: _key, value: token);
    } catch (_) {
      // Not remembering is better than failing to log in.
    }
  }

  @override
  Future<void> clear() async {
    try {
      await _storage.delete(key: _key);
    } catch (_) {}
  }
}

SessionStore sessionStore = MemorySessionStore();
