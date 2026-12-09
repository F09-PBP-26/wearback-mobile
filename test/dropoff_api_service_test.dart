import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wearback_mobile/features/account/services/auth_api_client.dart';
import 'package:wearback_mobile/features/account/services/auth_session.dart';
import 'package:wearback_mobile/features/dropoff/services/dropoff_api_service.dart';

void main() {
  test('loads and saves drop-off data with the authenticated Django session', () async {
    final requests = <http.Request>[];
    final cookieStore = MemorySessionCookieStore();
    await cookieStore.write('sessionid=session-value; csrftoken=csrf-value');

    final session = AuthSessionController(
      api: AuthApiClient(
        cookieStore: cookieStore,
        client: MockClient((request) async {
          requests.add(request);
          if (request.method == 'GET') {
            return http.Response(
              jsonEncode([
                {
                  'id': 5,
                  'name': 'Rumah',
                  'address': 'Jl. Mawar, Depok',
                  'latitude': -6.2,
                  'longitude': 106.8,
                  'updated_at': '2026-12-09T10:00:00Z',
                },
              ]),
              200,
            );
          }
          if (request.method == 'DELETE') {
            return http.Response('', 204);
          }
          return http.Response(
            jsonEncode({'id': 6, 'name': 'Kantor', 'address': 'Jl. Melati', 'latitude': -6.3, 'longitude': 106.9}),
            201,
          );
        }),
      ),
    );
    addTearDown(session.dispose);
    final service = DropoffApiService(session: session, endpoint: Uri.parse('https://example.test/api/v1/dropoff/'));

    final saved = await service.fetchSavedDropoffs();
    expect(saved.single.name, 'Rumah');
    expect(saved.single.latitude, -6.2);
    expect(saved.single.updatedAt, DateTime.utc(2026, 12, 9, 10));

    await service.saveDropoff(name: 'Kantor', address: 'Jl. Melati', latitude: -6.3, longitude: 106.9);
    expect(requests.map((request) => request.method), ['GET', 'POST']);
    expect(requests.last.headers['cookie'], 'sessionid=session-value; csrftoken=csrf-value');
    expect(requests.last.headers['x-csrftoken'], 'csrf-value');
    expect(requests.last.headers['referer'], 'https://example.test/api/v1/dropoff/');
    expect(jsonDecode(requests.last.body), {
      'name': 'Kantor',
      'address': 'Jl. Melati',
      'latitude': -6.3,
      'longitude': 106.9,
    });

    await service.deleteDropoff(5);
    expect(requests.last.method, 'DELETE');
    expect(requests.last.url.toString(), 'https://example.test/api/v1/dropoff/5/');
    expect(requests.last.headers['x-csrftoken'], 'csrf-value');
    expect(requests.last.headers['referer'], 'https://example.test/api/v1/dropoff/5/');
  });

  test('reports a clear Indonesian message when deleting a missing drop-off', () async {
    final session = AuthSessionController(
      api: AuthApiClient(client: MockClient((_) async => http.Response('{"detail":"Not found."}', 404))),
    );
    addTearDown(session.dispose);
    final service = DropoffApiService(session: session);

    await expectLater(
      service.deleteDropoff(99),
      throwsA(
        isA<DropoffApiException>()
            .having((error) => error.statusCode, 'status', 404)
            .having((error) => error.message, 'message', contains('tidak ditemukan')),
      ),
    );
  });

  test('turns unauthorized and HTML errors into safe Indonesian messages', () async {
    final session = AuthSessionController(
      api: AuthApiClient(client: MockClient((_) async => http.Response('<html>login required</html>', 403))),
    );
    addTearDown(session.dispose);
    final service = DropoffApiService(session: session);

    await expectLater(
      service.fetchSavedDropoffs(),
      throwsA(
        isA<DropoffApiException>()
            .having((error) => error.statusCode, 'status', 403)
            .having((error) => error.message, 'message', contains('Silakan masuk')),
      ),
    );
  });

  test('explains when the drop-off endpoint has not been deployed', () async {
    final session = AuthSessionController(
      api: AuthApiClient(client: MockClient((_) async => http.Response('<html>Not found</html>', 404))),
    );
    addTearDown(session.dispose);
    final service = DropoffApiService(session: session);

    await expectLater(
      service.saveDropoff(name: 'Rumah', address: 'Jl. Mawar', latitude: -6.2, longitude: 106.8),
      throwsA(
        isA<DropoffApiException>()
            .having((error) => error.statusCode, 'status', 404)
            .having((error) => error.message, 'message', contains('API Django sudah diperbarui')),
      ),
    );
  });
}
