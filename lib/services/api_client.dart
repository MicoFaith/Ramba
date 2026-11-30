import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../state/session.dart';

/// A problem to show the customer, already in plain words.
class ApiException implements Exception {
  const ApiException(this.message, {this.status, this.code});

  final String message;
  final int? status;

  /// A short machine-readable reason from the server, such as `wrong_code`.
  final String? code;

  @override
  String toString() => message;
}

/// Talks JSON to the Ramba backend (the `backend` folder).
///
/// The address defaults to this computer. For an Android emulator run with
/// `--dart-define=RAMBA_API=http://10.0.2.2:4000`, and for a real phone use
/// the server's public https address.
class ApiClient {
  ApiClient({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        _base = baseUrl ??
            const String.fromEnvironment(
              'RAMBA_API',
              defaultValue: 'http://localhost:4000',
            );

  final http.Client _client;
  final String _base;

  /// The full web address for a path the server gave us, such as a photo.
  String url(String path) => path.startsWith('http') ? path : '$_base$path';

  static const offline = ApiException(
    'We could not reach the server. Check your internet and try again.',
  );

  /// Sends a request and returns the JSON answer. With [signedIn] the login
  /// key is attached, and a "please log in again" answer ends the session.
  Future<Map<String, dynamic>> send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool signedIn = false,
    Duration timeout = const Duration(seconds: 20),
    String? tokenOverride,
  }) async {
    final token = tokenOverride ?? (signedIn ? session.token : null);
    final headers = {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    final uri = Uri.parse('$_base$path');
    try {
      final response = method == 'GET'
          ? await _client.get(uri, headers: headers).timeout(timeout)
          : await _client
              .post(uri, headers: headers, body: jsonEncode(body ?? {}))
              .timeout(timeout);

      Map<String, dynamic> decoded;
      try {
        decoded = jsonDecode(response.body) as Map<String, dynamic>;
      } on FormatException {
        throw offline;
      }
      if (response.statusCode >= 400) {
        if (response.statusCode == 401 && signedIn) {
          session.signOut();
          sessionExpired.value++;
        }
        throw ApiException(
          decoded['error'] as String? ??
              'Something went wrong. Please try again.',
          status: response.statusCode,
          code: decoded['code'] as String?,
        );
      }
      return decoded;
    } on TimeoutException {
      throw offline;
    } on http.ClientException {
      throw offline;
    }
  }
}

/// The client the services share.
ApiClient apiClient = ApiClient();
