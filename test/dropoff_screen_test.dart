import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:wearback_mobile/core/network/authenticated_session.dart';
import 'package:wearback_mobile/features/account/services/auth_api_client.dart';
import 'package:wearback_mobile/features/account/services/auth_session.dart';
import 'package:wearback_mobile/features/dropoff/models/dropoff_place.dart';
import 'package:wearback_mobile/features/dropoff/screens/dropoff_screen.dart';
import 'package:wearback_mobile/features/dropoff/services/dropoff_service.dart';

class _FakeAuthenticatedSession implements AuthenticatedSession {
  _FakeAuthenticatedSession({this.authenticated = true, List<Map<String, dynamic>>? initialSaved})
    : saved = List<Map<String, dynamic>>.from(initialSaved ?? const []);

  final bool authenticated;
  final List<Map<String, dynamic>> saved;
  final List<http.Request> requests = [];
  int _nextId = 100;

  @override
  bool get isAuthenticated => authenticated;

  @override
  Future<http.Response> get(Uri uri) async {
    requests.add(http.Request('GET', uri));
    return http.Response(jsonEncode(saved), 200);
  }

  @override
  Future<http.Response> postJson(Uri uri, {required Map<String, dynamic> body}) async {
    final request = http.Request('POST', uri)..body = jsonEncode(body);
    requests.add(request);
    final created = {'id': _nextId++, ...body, 'updated_at': '2026-12-09T12:00:00Z'};
    saved.insert(0, created);
    return http.Response(jsonEncode(created), 201);
  }

  @override
  Future<http.Response> delete(Uri uri) async {
    requests.add(http.Request('DELETE', uri));
    final segments = uri.pathSegments.where((segment) => segment.isNotEmpty).toList();
    final id = int.tryParse(segments.last);
    saved.removeWhere((item) => item['id'] == id);
    return http.Response('', 204);
  }
}

class _FakeLocationService extends DropoffService {
  _FakeLocationService() : super(client: MockClient((_) async => http.Response('{}', 200)));

  static const nearby = [
    DropoffPlace(
      id: 1,
      name: 'Kantor Pos Depok',
      latitude: -6.3701,
      longitude: 106.8312,
      address: 'Jl. Margonda Raya No. 1, Depok',
      distanceInMeters: 350,
    ),
  ];

  static const searchHit = DropoffPlace(
    id: 2,
    name: 'Perpustakaan UI',
    latitude: -6.3645,
    longitude: 106.8286,
    address: 'Perpustakaan UI, Pondok Cina, Depok',
    distanceInMeters: 800,
  );

  @override
  Future<List<DropoffPlace>> getNearbyDropoffPlaces({
    required double latitude,
    required double longitude,
    int radiusMeters = 5000,
  }) async => nearby;

  @override
  Future<String> reverseGeocode({required double latitude, required double longitude}) async =>
      'Jl. Salemba Raya, Jakarta';

  @override
  Future<List<DropoffPlace>> searchPlaces(String query, {double? latitude, double? longitude, int limit = 5}) async =>
      const [searchHit];
}

void main() {
  testWidgets('renders saved locations and focuses the selected address on the map', (tester) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final session = AuthSessionController(
      api: AuthApiClient(
        client: MockClient((request) async {
          expect(request.url.path, '/api/v1/dropoff/');
          return http.Response(
            '[{"id":7,"name":"Rumah","address":"Jl. Anggrek, Depok","latitude":-6.1751,"longitude":106.8650}]',
            200,
          );
        }),
      ),
    );
    addTearDown(session.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: DropoffScreen(
          session: session,
          locationService: _FakeLocationService(),
          currentLocationFetcher: () async => const LatLng(-6.2, 106.816666),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.ensureVisible(find.text('Rumah'));
    await tester.tap(find.text('Rumah'));
    await tester.pump();

    expect(find.text('Jl. Anggrek, Depok'), findsNWidgets(2));
    expect(find.text('Koordinat: -6.175100, 106.865000'), findsOneWidget);
    final tileLayer = tester.widget<TileLayer>(find.byType(TileLayer));
    expect(tileLayer.urlTemplate, 'https://tile.openstreetmap.org/{z}/{x}/{y}.png');
    expect(tileLayer.tileProvider.headers['User-Agent'], contains('WearBackMobile/1.0'));
    expect(tileLayer.tileProvider.headers['Referer'], isNotEmpty);
  });

  testWidgets('selects nearby drop-off, saves to Django, and deletes a saved location', (tester) async {
    tester.view.physicalSize = const Size(450, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final session = _FakeAuthenticatedSession(
      initialSaved: [
        {'id': 7, 'name': 'Rumah Lama', 'address': 'Jl. Mawar, Depok', 'latitude': -6.21, 'longitude': 106.82},
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: DropoffScreen(
          session: session,
          locationService: _FakeLocationService(),
          currentLocationFetcher: () async => const LatLng(-6.37, 106.83),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Pilih titik drop-off terdekat dari daftar Overpass.
    await tester.ensureVisible(find.text('Kantor Pos Depok'));
    await tester.tap(find.text('Kantor Pos Depok'));
    await tester.pump();

    expect(find.text('Koordinat: -6.370100, 106.831200'), findsOneWidget);

    // Simpan ke backend Django.
    await tester.ensureVisible(find.text('Simpan Lokasi Drop-off'));
    await tester.tap(find.text('Simpan Lokasi Drop-off'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(session.requests.any((request) => request.method == 'POST'), isTrue);
    expect(find.text('Alamat drop-off berhasil disimpan.'), findsOneWidget);

    // Hapus alamat tersimpan melalui DELETE /api/v1/dropoff/<id>/.
    await tester.ensureVisible(find.text('Rumah Lama'));
    final deleteButton = find.descendant(
      of: find.widgetWithText(ListTile, 'Rumah Lama'),
      matching: find.byTooltip('Hapus alamat'),
    );
    await tester.tap(deleteButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(session.requests.any((request) => request.method == 'DELETE' && request.url.path.endsWith('/7/')), isTrue);
    expect(find.text('Rumah Lama'), findsNothing);
    expect(find.text('Alamat drop-off berhasil dihapus.'), findsOneWidget);
  });

  testWidgets('searches address and handles GPS failure cleanly', (tester) async {
    tester.view.physicalSize = const Size(450, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final session = _FakeAuthenticatedSession();

    await tester.pumpWidget(
      MaterialApp(
        home: DropoffScreen(
          session: session,
          locationService: _FakeLocationService(),
          currentLocationFetcher: () async => throw const DropoffLocationException('GPS perangkat belum aktif.'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Cari alamat melalui kolom pencarian.
    await tester.enterText(find.byType(TextField).first, 'Perpustakaan UI');
    await tester.tap(find.text('Cari'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Perpustakaan UI, Pondok Cina, Depok'), findsOneWidget);
    await tester.tap(find.text('Perpustakaan UI, Pondok Cina, Depok'));
    await tester.pump();

    expect(find.text('Koordinat: -6.364500, 106.828600'), findsOneWidget);

    // Menekan tombol lokasi saya saat GPS mati menampilkan pesan aman tanpa crash.
    await tester.tap(find.byTooltip('Lokasi saya'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('GPS perangkat belum aktif.'), findsOneWidget);
  });

  testWidgets('prompts login when a guest tries to save a location', (tester) async {
    tester.view.physicalSize = const Size(450, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final session = _FakeAuthenticatedSession(authenticated: false);

    await tester.pumpWidget(
      MaterialApp(
        home: DropoffScreen(
          session: session,
          locationService: _FakeLocationService(),
          currentLocationFetcher: () async => const LatLng(-6.37, 106.83),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.ensureVisible(find.text('Kantor Pos Depok'));
    await tester.tap(find.text('Kantor Pos Depok'));
    await tester.pump();

    await tester.ensureVisible(find.text('Simpan Lokasi Drop-off'));
    await tester.tap(find.text('Simpan Lokasi Drop-off'));
    await tester.pump();

    expect(find.text('Silakan masuk terlebih dahulu untuk menyimpan alamat drop-off.'), findsOneWidget);
    expect(session.requests.where((request) => request.method == 'POST'), isEmpty);
  });
}
