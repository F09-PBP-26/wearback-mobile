import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:wearback_mobile/features/dropoff/services/dropoff_service.dart';

void main() {
  group('DropoffService Tests', () {
    // TEST 1: Berhasil mengambil dan mengurutkan lokasi.
    test('Berhasil mengambil dan mengurutkan lokasi terdekat', () async {
      final mockClient = MockClient((request) async {
        expect(request.method, 'POST');

        expect(request.url.toString(), 'https://overpass-api.de/api/interpreter');

        return http.Response(
          jsonEncode({
            'elements': [
              {
                'type': 'node',
                'id': 101,
                'lat': -6.210000,
                'lon': 106.816666,
                'tags': {'name': 'Kantor Pos Jauh', 'amenity': 'post_office', 'addr:city': 'Jakarta'},
              },
              {
                'type': 'node',
                'id': 102,
                'lat': -6.200000,
                'lon': 106.816666,
                'tags': {'name': 'Kantor Pos Terdekat', 'amenity': 'post_office', 'addr:city': 'Jakarta'},
              },
              {
                'type': 'node',
                'id': 103,
                'lat': -6.205000,
                'lon': 106.816666,
                'tags': {'name': 'Parcel Point', 'parcel_pickup': 'yes'},
              },
            ],
          }),
          200,
        );
      });

      final service = DropoffService(client: mockClient);

      final places = await service.getNearbyDropoffPlaces(
        latitude: -6.200000,
        longitude: 106.816666,
        radiusMeters: 5000,
      );

      // Memastikan seluruh lokasi berhasil diproses.
      expect(places.length, 3);

      // Memastikan lokasi diurutkan berdasarkan jarak.
      expect(places[0].name, 'Kantor Pos Terdekat');
      expect(places[1].name, 'Parcel Point');
      expect(places[2].name, 'Kantor Pos Jauh');

      // Lokasi dengan koordinat sama memiliki jarak 0.
      expect(places[0].distanceInMeters, 0);

      // Memastikan alamat berhasil diproses.
      expect(places[0].address, 'Jakarta');
    });

    // TEST 2: Mengabaikan lokasi tanpa koordinat.
    test('Melewati lokasi yang tidak memiliki koordinat', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'elements': [
              {
                'type': 'node',
                'id': 201,
                'tags': {'name': 'Lokasi Tanpa Koordinat'},
              },
              {
                'type': 'node',
                'id': 202,
                'lat': -6.200000,
                'lon': 106.816666,
                'tags': {'name': 'Lokasi Valid'},
              },
            ],
          }),
          200,
        );
      });

      final service = DropoffService(client: mockClient);

      final places = await service.getNearbyDropoffPlaces(latitude: -6.200000, longitude: 106.816666);

      expect(places.length, 1);
      expect(places.first.name, 'Lokasi Valid');
    });

    // TEST 3: Menangani HTTP error.
    test('Menangani HTTP error dari Overpass API', () async {
      final mockClient = MockClient((request) async {
        return http.Response('Internal Server Error', 500);
      });

      final service = DropoffService(client: mockClient);

      expect(service.getNearbyDropoffPlaces(latitude: -6.200000, longitude: 106.816666), throwsA(isA<Exception>()));
    });

    // TEST 4: Mengembalikan list kosong.
    test('Mengembalikan list kosong jika tidak ada lokasi', () async {
      final mockClient = MockClient((request) async {
        return http.Response(jsonEncode({'elements': <Map<String, dynamic>>[]}), 200);
      });

      final service = DropoffService(client: mockClient);

      final places = await service.getNearbyDropoffPlaces(latitude: -6.200000, longitude: 106.816666);

      expect(places, isEmpty);
    });

    test('reverseGeocode mengembalikan display_name dari Nominatim', () async {
      late http.Request captured;
      final service = DropoffService(
        client: MockClient((request) async {
          captured = request;
          return http.Response(jsonEncode({'display_name': 'Perpustakaan UI, Depok'}), 200);
        }),
      );
      addTearDown(service.close);

      final address = await service.reverseGeocode(latitude: -6.3645, longitude: 106.8286);

      expect(captured.url.host, 'nominatim.openstreetmap.org');
      expect(captured.url.path, '/reverse');
      expect(address, 'Perpustakaan UI, Depok');
    });

    test('searchPlaces memproses hasil pencarian dan mengabaikan koordinat tidak valid', () async {
      late http.Request captured;
      final service = DropoffService(
        client: MockClient((request) async {
          captured = request;
          return http.Response(
            jsonEncode([
              {'place_id': 1, 'display_name': 'Koordinat kosong', 'lat': '', 'lon': '106.8'},
              {
                'place_id': 42,
                'name': 'Kantor Pos Depok',
                'display_name': 'Kantor Pos Depok, Jl. Margonda Raya, Depok',
                'lat': '-6.370000',
                'lon': '106.830000',
              },
            ]),
            200,
          );
        }),
      );
      addTearDown(service.close);

      final results = await service.searchPlaces('kantor pos depok', latitude: -6.370000, longitude: 106.830000);

      expect(captured.url.path, '/search');
      expect(captured.url.queryParameters['q'], 'kantor pos depok');
      expect(results, hasLength(1));
      expect(results.single.id, 42);
      expect(results.single.name, 'Kantor Pos Depok');
      expect(results.single.address, 'Kantor Pos Depok, Jl. Margonda Raya, Depok');
      expect(results.single.distanceInMeters, 0);
    });

    test('searchPlaces menolak kata kunci kosong dan error JSON non-list', () async {
      final service = DropoffService(
        client: MockClient((_) async => http.Response(jsonEncode({'error': 'Unable to geocode'}), 200)),
      );
      addTearDown(service.close);

      expect(() => service.searchPlaces('   '), throwsArgumentError);
      await expectLater(service.searchPlaces('depok'), throwsA(isA<DropoffLocationException>()));
    });

    test('getNearbyDropoffPlaces beralih ke mirror Overpass saat server utama 502', () async {
      final hosts = <String>[];
      final service = DropoffService(
        client: MockClient((request) async {
          hosts.add(request.url.host);
          if (request.url.host == 'overpass-api.de') {
            return http.Response('Bad Gateway', 502);
          }
          return http.Response(
            jsonEncode({
              'elements': [
                {
                  'type': 'node',
                  'id': 301,
                  'lat': -6.200000,
                  'lon': 106.816666,
                  'tags': {'name': 'Kantor Pos Mirror', 'amenity': 'post_office'},
                },
              ],
            }),
            200,
          );
        }),
      );
      addTearDown(service.close);

      final places = await service.getNearbyDropoffPlaces(latitude: -6.200000, longitude: 106.816666);

      expect(hosts, ['overpass-api.de', 'overpass.kumi.systems']);
      expect(places.single.name, 'Kantor Pos Mirror');
    });
  });
}
