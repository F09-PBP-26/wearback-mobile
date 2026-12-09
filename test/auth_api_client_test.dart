import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wearback_mobile/features/account/services/auth_api_client.dart';
import 'package:wearback_mobile/features/account/services/auth_session.dart';

void main() {
  test('registers, starts a shared session, updates profile, and clears cookies on logout', () async {
    final requests = <http.Request>[];
    final client = AuthApiClient(
      client: MockClient((request) async {
        requests.add(request);
        switch (request.url.path) {
          case '/api/auth/register/':
            expect(jsonDecode(request.body), {
              'email': 'alya@example.com',
              'password': 'secret123',
              'first_name': 'Alya',
              'last_name': 'Wijaya',
              'location': 'Depok',
            });
            return http.Response('{"status":true,"user":{"id":12,"username":"alya_123"}}', 201);
          case '/api/auth/login/':
            return http.Response(
              '{"status":true,"csrf_token":"csrf-from-body","user":{"id":12,"username":"alya_123","email":"alya@example.com","first_name":"Alya","last_name":"Wijaya","full_name":"Alya Wijaya","location":"Depok"}}',
              200,
              headers: {'set-cookie': 'sessionid=abc123; Path=/; HttpOnly, csrftoken=csrf123; Path=/'},
            );
          case '/api/auth/profile/':
            expect(request.headers['cookie'], 'sessionid=abc123; csrftoken=csrf-from-body');
            if (request.method == 'GET') {
              expect(request.headers['x-csrftoken'], 'csrf-from-body');
              return http.Response(
                '{"status":true,"user":{"id":12,"username":"alya_123","email":"alya@example.com","first_name":"Alya","last_name":"Wijaya","full_name":"Alya Wijaya","location":"Depok"}}',
                200,
              );
            }
            expect(request.method, 'PATCH');
            expect(request.headers['x-csrftoken'], 'csrf-from-body');
            return http.Response(
              '{"status":true,"message":"Profil diperbarui.","user":{"id":12,"username":"alya_123","email":"alya@example.com","first_name":"Alya","last_name":"Wijaya","full_name":"Alya Wijaya","location":"Bandung"}}',
              200,
            );
          case '/api/auth/logout/':
            expect(request.headers['cookie'], 'sessionid=abc123; csrftoken=csrf-from-body');
            return http.Response('{"status":true,"message":"Logout berhasil."}', 200);
          default:
            return http.Response('Not found', 404);
        }
      }),
    );
    final session = AuthSessionController(api: client);
    addTearDown(session.dispose);

    await session.register(
      email: 'alya@example.com',
      password: 'secret123',
      firstName: 'Alya',
      lastName: 'Wijaya',
      location: 'Depok',
    );
    expect(session.user?.id, 12);
    expect(await session.sessionHeaders(), {
      'Cookie': 'sessionid=abc123; csrftoken=csrf-from-body',
      'X-CSRFToken': 'csrf-from-body',
    });

    await session.updateProfile(email: 'alya@example.com', firstName: 'Alya', lastName: 'Wijaya', location: 'Bandung');
    expect(session.user?.location, 'Bandung');
    await session.logout();

    expect(session.user, isNull);
    expect(await session.sessionHeaders(), isEmpty);
    expect(requests.map((request) => request.method), ['POST', 'POST', 'GET', 'PATCH', 'POST']);
  });

  test('converts backend validation errors and HTML responses into safe messages', () async {
    final invalid = AuthApiClient(
      client: MockClient(
        (_) async => http.Response('{"status":false,"errors":{"email":["Email sudah terdaftar."]}}', 400),
      ),
    );
    addTearDown(invalid.close);
    await expectLater(
      invalid.register(email: 'used@example.com', password: 'secret123', firstName: 'A', lastName: 'B', location: ''),
      throwsA(
        isA<AuthApiException>()
            .having((error) => error.statusCode, 'status', 400)
            .having((error) => error.message, 'message', 'Email sudah terdaftar.')
            .having((error) => error.fieldErrors['email'], 'email errors', ['Email sudah terdaftar.']),
      ),
    );

    final html = AuthApiClient(client: MockClient((_) async => http.Response('<html>Server error</html>', 500)));
    addTearDown(html.close);
    await expectLater(
      html.login(email: 'a@example.com', password: 'secret123'),
      throwsA(isA<AuthApiException>().having((error) => error.message, 'message', 'Permintaan akun gagal. Coba lagi.')),
    );
  });

  test('clears the local session even when the logout request fails', () async {
    final session = AuthSessionController(
      api: AuthApiClient(
        client: MockClient((request) async {
          if (request.url.path == '/api/auth/login/') {
            return http.Response(
              '{"status":true,"user":{"id":12,"username":"alya_123","email":"alya@example.com"}}',
              200,
              headers: {'set-cookie': 'sessionid=abc123; Path=/; HttpOnly'},
            );
          }
          if (request.url.path == '/api/auth/profile/') {
            return http.Response(
              '{"status":true,"user":{"id":12,"username":"alya_123","email":"alya@example.com"}}',
              200,
            );
          }
          return http.Response('<html>Unavailable</html>', 503);
        }),
      ),
    );
    addTearDown(session.dispose);
    await session.login(email: 'alya@example.com', password: 'secret123');

    await expectLater(session.logout(), throwsA(isA<AuthApiException>()));
    expect(session.user, isNull);
    expect(await session.sessionHeaders(), isEmpty);
  });
  test('does not mark login successful without a session cookie', () async {
    final client = AuthApiClient(
      client: MockClient(
        (_) async =>
            http.Response('{"status":true,"user":{"id":12,"username":"alya_123","email":"alya@example.com"}}', 200),
      ),
    );
    addTearDown(client.close);

    await expectLater(
      client.login(email: 'alya@example.com', password: 'secret123'),
      throwsA(
        isA<AuthApiException>().having(
          (error) => error.message,
          'message',
          'Login berhasil, tetapi sesi belum terbentuk. Silakan coba masuk kembali.',
        ),
      ),
    );
  });

  test('clears the stale session after a protected profile request is rejected', () async {
    final session = AuthSessionController(
      api: AuthApiClient(
        client: MockClient((request) async {
          if (request.url.path == '/api/auth/login/') {
            return http.Response(
              '{"status":true,"user":{"id":12,"username":"alya_123","email":"alya@example.com"}}',
              200,
              headers: {'set-cookie': 'sessionid=abc123; Path=/; HttpOnly'},
            );
          }
          if (request.url.path == '/api/auth/profile/' && request.method == 'GET') {
            return http.Response(
              '{"status":true,"user":{"id":12,"username":"alya_123","email":"alya@example.com"}}',
              200,
            );
          }
          return http.Response('{"detail":"Authentication credentials were not provided."}', 403);
        }),
      ),
    );
    addTearDown(session.dispose);
    await session.login(email: 'alya@example.com', password: 'secret123');

    await expectLater(
      session.updateProfile(email: 'alya@example.com', firstName: 'Alya', lastName: 'Wijaya', location: 'Depok'),
      throwsA(
        isA<AuthApiException>().having(
          (error) => error.message,
          'message',
          'Sesi login tidak valid atau telah berakhir. Silakan masuk kembali.',
        ),
      ),
    );
    expect(session.user, isNull);
    expect(await session.sessionHeaders(), isEmpty);
  });

  test('sends Referer on mutating requests and does not follow redirects in authenticatedGet', () async {
    final seenReferers = <String, String?>{};
    bool? getFollowRedirects;
    final client = AuthApiClient(
      client: MockClient((request) async {
        seenReferers['${request.method} ${request.url.path}'] = request.headers['Referer'];
        if (request.url.path == '/api/auth/login/') {
          return http.Response(
            '{"status":true,"user":{"id":12,"username":"alya","email":"alya@example.com"}}',
            200,
            headers: {'set-cookie': 'sessionid=s1; Path=/; HttpOnly, csrftoken=c1; Path=/'},
          );
        }
        if (request.url.path == '/api/auth/profile/' && request.method == 'GET') {
          return http.Response('{"status":true,"user":{"id":12,"username":"alya","email":"alya@example.com"}}', 200);
        }
        if (request.url.path == '/api/reviews/') {
          getFollowRedirects = request.followRedirects;
          return http.Response('', 302, headers: {'location': '/login/'});
        }
        return http.Response(
          '{"status":true,"user":{"id":12,"username":"alya","email":"alya@example.com","location":"Bogor"}}',
          200,
        );
      }),
    );
    addTearDown(client.close);

    await client.login(email: 'alya@example.com', password: 'secret123');
    await client.updateProfile(email: 'alya@example.com', firstName: 'Alya', lastName: 'W', location: 'Bogor');
    final reviewResp = await client.authenticatedGet(Uri.parse('https://example.test/api/reviews/'));
    await client.logout();

    expect(seenReferers['POST /api/auth/login/'], isNotNull);
    expect(seenReferers['PATCH /api/auth/profile/'], isNotNull);
    expect(seenReferers['POST /api/auth/logout/'], isNotNull);
    expect(seenReferers['GET /api/auth/profile/'], isNull);
    expect(getFollowRedirects, isFalse);
    expect(reviewResp.statusCode, 302);
  });

  test('removes cookies when server sends Max-Age=0 or quoted empty deletion cookies', () async {
    final client = AuthApiClient(
      client: MockClient((request) async {
        if (request.url.path == '/api/auth/login/') {
          return http.Response(
            '{"status":true,"user":{"id":1,"username":"u","email":"u@example.com"}}',
            200,
            headers: {'set-cookie': 'sessionid=abc; Path=/, csrftoken=xyz; Path=/'},
          );
        }
        if (request.url.path == '/api/auth/profile/') {
          return http.Response('{"status":true,"user":{"id":1,"username":"u","email":"u@example.com"}}', 200);
        }
        return http.Response(
          '{}',
          200,
          headers: {'set-cookie': 'sessionid=""; expires=Thu, 01 Jan 1970 00:00:00 GMT; Max-Age=0; Path=/'},
        );
      }),
    );
    addTearDown(client.close);

    await client.login(email: 'u@example.com', password: 'secret');
    expect((await client.sessionHeaders())['Cookie'], contains('sessionid=abc'));

    await client.authenticatedGet(Uri.parse('https://example.test/api/ping/'));
    final headers = await client.sessionHeaders();
    expect(headers['Cookie'], isNot(contains('sessionid')));
    expect(headers['Cookie'], contains('csrftoken=xyz'));
  });

  test('clears cookies if fetchProfile fails with 500 during login', () async {
    final client = AuthApiClient(
      client: MockClient((request) async {
        if (request.url.path == '/api/auth/login/') {
          return http.Response(
            '{"status":true,"user":{"id":1,"username":"u","email":"u@example.com"}}',
            200,
            headers: {'set-cookie': 'sessionid=abc; Path=/'},
          );
        }
        return http.Response('{"detail":"Server error"}', 500);
      }),
    );
    addTearDown(client.close);

    await expectLater(client.login(email: 'u@example.com', password: 'secret'), throwsA(isA<AuthApiException>()));
    expect(await client.sessionHeaders(), isEmpty);
  });

  test('slow restore returning 401 does not wipe out a newer login session', () async {
    final store = MemorySessionCookieStore();
    await store.write('sessionid=stale-session');
    final restoreCompleter = Completer<http.Response>();
    final client = AuthApiClient(
      cookieStore: store,
      client: MockClient((request) async {
        if (request.url.path == '/api/auth/profile/' && request.headers['cookie'] == 'sessionid=stale-session') {
          return restoreCompleter.future;
        }
        if (request.url.path == '/api/auth/login/') {
          return http.Response(
            '{"status":true,"user":{"id":22,"username":"baru","email":"baru@example.com"}}',
            200,
            headers: {'set-cookie': 'sessionid=fresh-session; Path=/'},
          );
        }
        if (request.url.path == '/api/auth/profile/') {
          return http.Response('{"status":true,"user":{"id":22,"username":"baru","email":"baru@example.com"}}', 200);
        }
        return http.Response('{}', 404);
      }),
    );
    final session = AuthSessionController(api: client);
    addTearDown(session.dispose);

    final restoreFuture = session.restore();
    await Future<void>.delayed(Duration.zero);
    await session.login(email: 'baru@example.com', password: 'secret123');
    expect(session.user?.id, 22);

    restoreCompleter.complete(http.Response('{"detail":"Unauthorized"}', 401));
    await restoreFuture;

    expect(session.user?.id, 22);
    expect((await session.sessionHeaders())['Cookie'], contains('sessionid=fresh-session'));
  });

  test('AuthSessionController safely ignores notifyListeners after dispose during async restore', () async {
    final store = MemorySessionCookieStore();
    await store.write('sessionid=stale');
    final completer = Completer<http.Response>();
    final session = AuthSessionController(
      api: AuthApiClient(cookieStore: store, client: MockClient((_) => completer.future)),
    );

    final restoreFuture = session.restore();
    await Future<void>.delayed(Duration.zero);
    session.dispose();
    completer.complete(http.Response('{"status":true,"user":{"id":1,"username":"u"}}', 200));
    await restoreFuture;
  });
}
