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
              '{"status":true,"user":{"id":12,"username":"alya_123","email":"alya@example.com","first_name":"Alya","last_name":"Wijaya","full_name":"Alya Wijaya","location":"Depok"}}',
              200,
              headers: {'set-cookie': 'sessionid=abc123; Path=/; HttpOnly, csrftoken=csrf123; Path=/'},
            );
          case '/api/auth/profile/':
            expect(request.method, 'PATCH');
            expect(request.headers['cookie'], 'sessionid=abc123; csrftoken=csrf123');
            expect(request.headers['x-csrftoken'], 'csrf123');
            return http.Response(
              '{"status":true,"message":"Profil diperbarui.","user":{"id":12,"username":"alya_123","email":"alya@example.com","first_name":"Alya","last_name":"Wijaya","full_name":"Alya Wijaya","location":"Bandung"}}',
              200,
            );
          case '/api/auth/logout/':
            expect(request.headers['cookie'], 'sessionid=abc123; csrftoken=csrf123');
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
    expect(await session.sessionHeaders(), {'Cookie': 'sessionid=abc123; csrftoken=csrf123', 'X-CSRFToken': 'csrf123'});

    await session.updateProfile(email: 'alya@example.com', firstName: 'Alya', lastName: 'Wijaya', location: 'Bandung');
    expect(session.user?.location, 'Bandung');
    await session.logout();

    expect(session.user, isNull);
    expect(await session.sessionHeaders(), isEmpty);
    expect(requests.map((request) => request.method), ['POST', 'POST', 'PATCH', 'POST']);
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
}
