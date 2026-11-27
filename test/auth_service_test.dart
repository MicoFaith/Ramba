import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:ramba/models/auth_destination.dart';
import 'package:ramba/services/api_client.dart';
import 'package:ramba/services/auth_service.dart';
import 'package:ramba/services/session_store.dart';
import 'package:ramba/state/session.dart';

const _user = '{"id":"u1","name":"Faith Mico","email":"faith@gmail.com","phone":null}';

void main() {
  late MemorySessionStore store;
  late List<http.Request> requests;

  HttpAuthService service(
    http.Response Function(http.Request request) answer,
  ) {
    requests = [];
    return HttpAuthService(
      client: ApiClient(
        baseUrl: 'http://api.test',
        client: MockClient((request) async {
          requests.add(request);
          return answer(request);
        }),
      ),
    );
  }

  setUp(() {
    store = MemorySessionStore();
    sessionStore = store;
    session.signOut();
  });
  tearDown(() {
    session.signOut();
    sessionStore = MemorySessionStore();
  });

  final faith = AuthDestination.email('Faith@Gmail.com');

  test('login sends the password, then the code signs the person in', () async {
    final auth = service((request) {
      if (request.url.path == '/api/auth/login') {
        return http.Response('{"ok":true,"devCode":"482913"}', 200);
      }
      return http.Response('{"token":"tok-1","user":$_user}', 200);
    });

    await auth.startLogin(to: faith, password: 'secret12');
    expect(jsonDecode(requests.single.body), {
      'identifier': 'faith@gmail.com',
      'password': 'secret12',
    });
    expect(auth.codeHint, contains('482913'));

    final ok = await auth.verifyCode(faith, OtpPurpose.login, '482913');
    expect(ok, isTrue);
    expect(jsonDecode(requests.last.body)['purpose'], 'login');
    expect(session.signedIn, isTrue);
    expect(session.user!.name, 'Faith Mico');
    expect(session.token, 'tok-1');
    expect(await store.read(), 'tok-1');
  });

  test('a wrong password shows the server message', () async {
    final auth = service(
      (_) => http.Response('{"error":"Email or password is incorrect."}', 401),
    );
    await expectLater(
      auth.startLogin(to: faith, password: 'nope'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          'Email or password is incorrect.',
        ),
      ),
    );
    expect(session.signedIn, isFalse);
  });

  test('a wrong code returns false and an expired code throws', () async {
    var expired = false;
    final auth = service(
      (_) => expired
          ? http.Response('{"error":"That code expired.","code":"code_expired"}', 400)
          : http.Response('{"error":"That code is incorrect.","code":"wrong_code"}', 400),
    );
    expect(await auth.verifyCode(faith, OtpPurpose.login, '000000'), isFalse);
    expired = true;
    await expectLater(
      auth.verifyCode(faith, OtpPurpose.login, '000000'),
      throwsA(isA<ApiException>()),
    );
  });

  test('password reset keeps the reset key for the last step', () async {
    final auth = service((request) {
      if (request.url.path == '/api/auth/verify') {
        return http.Response('{"resetToken":"reset-abc"}', 200);
      }
      return http.Response('{"ok":true}', 200);
    });
    expect(await auth.verifyCode(faith, OtpPurpose.resetPassword, '123456'), isTrue);
    expect(session.signedIn, isFalse); // a reset does not log in
    await auth.resetPassword(faith, 'brandnew99');
    expect(jsonDecode(requests.last.body), {
      'resetToken': 'reset-abc',
      'password': 'brandnew99',
    });
  });

  test('the saved login is brought back when the app opens', () async {
    await store.write('tok-saved');
    final auth = service((request) {
      expect(request.headers['Authorization'], 'Bearer tok-saved');
      return http.Response('{"user":$_user}', 200);
    });
    expect(await auth.restoreSession(), isTrue);
    expect(session.user!.email, 'faith@gmail.com');
  });

  test('a rejected saved login is forgotten, an offline one is kept', () async {
    await store.write('tok-old');
    var auth = service((_) => http.Response('{"error":"Please log in again."}', 401));
    expect(await auth.restoreSession(), isFalse);
    expect(await store.read(), isNull);

    await store.write('tok-keep');
    requests = [];
    auth = HttpAuthService(
      client: ApiClient(
        baseUrl: 'http://api.test',
        client: MockClient((_) async => throw http.ClientException('offline')),
      ),
    );
    expect(await auth.restoreSession(), isFalse);
    expect(await store.read(), 'tok-keep');
  });

  test('logout clears the session even if the server cannot be reached', () async {
    session.signIn('tok-1', const AccountUser(id: 'u1', name: 'Faith'));
    await store.write('tok-1');
    final auth = HttpAuthService(
      client: ApiClient(
        baseUrl: 'http://api.test',
        client: MockClient((_) async => throw http.ClientException('offline')),
      ),
    );
    await auth.logout();
    expect(session.signedIn, isFalse);
    expect(await store.read(), isNull);
  });
}
