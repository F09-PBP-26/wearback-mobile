import 'dart:async';
import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:wearback_mobile/features/dropoff/models/dropoff_place.dart';

class DropoffLocationException implements Exception {
  const DropoffLocationException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Service untuk mengambil lokasi layanan pengiriman
/// dari OpenStreetMap menggunakan Overpass API.
class DropoffService {
  static const String _overpassUrl = 'https://overpass-api.de/api/interpreter';
  static const String _nominatimUrl = 'https://nominatim.openstreetmap.org/reverse';

  // HTTP client dapat diganti dengan MockClient saat testing.
  final http.Client _client;

  DropoffService({http.Client? client}) : _client = client ?? http.Client();

  void close() => _client.close();

  Future<String> reverseGeocode({required double latitude, required double longitude}) async {
    try {
      final response = await _client
          .get(
            Uri.parse(
              _nominatimUrl,
            ).replace(queryParameters: {'format': 'jsonv2', 'lat': latitude.toString(), 'lon': longitude.toString()}),
            headers: const {'Accept': 'application/json', 'User-Agent': 'WearBackMobile/1.0'},
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) {
        throw const DropoffLocationException('Alamat tidak dapat dicari. Silakan masukkan alamat secara manual.');
      }

      final result = jsonDecode(response.body);
      if (result is! Map<String, dynamic> || result['display_name'] is! String) {
        throw const DropoffLocationException('Server peta tidak mengirimkan alamat yang valid.');
      }
      return (result['display_name'] as String).trim();
    } on TimeoutException {
      throw const DropoffLocationException('Pencarian alamat terlalu lama. Silakan masukkan alamat secara manual.');
    } on http.ClientException {
      throw const DropoffLocationException('Tidak dapat terhubung ke layanan peta. Periksa koneksi internet.');
    } on FormatException {
      throw const DropoffLocationException('Server peta tidak mengirimkan alamat yang valid.');
    }
  }

  /// Mengambil titik layanan di sekitar koordinat pengguna.
  ///
  /// latitude       : Garis lintang pengguna.
  /// longitude      : Garis bujur pengguna.
  /// radiusMeters   : Radius pencarian dalam meter.
  ///
  /// Mengembalikan daftar DropoffPlace yang sudah
  /// diurutkan dari jarak terdekat.
  Future<List<DropoffPlace>> getNearbyDropoffPlaces({
    required double latitude,
    required double longitude,
    int radiusMeters = 5000,
  }) async {
    if (radiusMeters <= 0) {
      throw ArgumentError('Radius harus lebih besar dari 0.');
    }

    final query =
        '''
      [out:json][timeout:25];
      (
        nwr(around:$radiusMeters,$latitude,$longitude)
          ["amenity"~"^(parcel_locker|post_office)\$"];
        nwr(around:$radiusMeters,$latitude,$longitude)
          ["parcel_pickup"="yes"];
      );
      out center tags;
    ''';

    try {
      // Mengirim request ke Overpass API.
      final response = await _client
          .post(
            Uri.parse(_overpassUrl),
            headers: {'Content-Type': 'application/x-www-form-urlencoded'},
            body: {'data': query},
          )
          .timeout(const Duration(seconds: 30));

      // Memeriksa status HTTP.
      if (response.statusCode != 200) {
        throw Exception(
          'Gagal mengambil data lokasi. '
          'HTTP ${response.statusCode}',
        );
      }

      // Mengubah JSON response menjadi Map.
      final Map<String, dynamic> result = jsonDecode(response.body) as Map<String, dynamic>;

      // Mengambil daftar elemen dari response.
      final List<dynamic> elements = result['elements'] as List<dynamic>? ?? [];

      final List<DropoffPlace> places = [];

      // Memproses setiap lokasi.
      for (final element in elements) {
        final Map<String, dynamic> item = Map<String, dynamic>.from(element as Map);

        final Map<String, dynamic> tags = item['tags'] is Map
            ? Map<String, dynamic>.from(item['tags'] as Map<dynamic, dynamic>)
            : <String, dynamic>{};

        // Node memiliki koordinat langsung.
        // Way dan relation menggunakan koordinat center.
        final Map<String, dynamic> coordinates = item['center'] is Map
            ? Map<String, dynamic>.from(item['center'] as Map<dynamic, dynamic>)
            : item;

        final double? placeLatitude = (coordinates['lat'] as num?)?.toDouble();

        final double? placeLongitude = (coordinates['lon'] as num?)?.toDouble();

        // Lewati lokasi yang tidak memiliki koordinat.
        if (placeLatitude == null || placeLongitude == null) {
          continue;
        }

        // Menghitung jarak dari pengguna ke lokasi.
        final double distance = Geolocator.distanceBetween(latitude, longitude, placeLatitude, placeLongitude);

        // Mengambil nama lokasi.
        final String name = (tags['name'] ?? tags['operator'])?.toString() ?? 'Titik layanan pengiriman';

        // Mengambil informasi alamat.
        final List<String> addressParts = [
          tags['addr:street'] ?? '',
          tags['addr:suburb'] ?? '',
          tags['addr:city'] ?? '',
        ].where((part) => part.toString().isNotEmpty).map((part) => part.toString()).toList();

        final String address = addressParts.isEmpty ? 'Alamat tidak tersedia' : addressParts.join(', ');

        // Membuat objek DropoffPlace.
        places.add(
          DropoffPlace(
            id: item['id'] as int,
            name: name,
            latitude: placeLatitude,
            longitude: placeLongitude,
            address: address,
            distanceInMeters: distance,
          ),
        );
      }

      // Mengurutkan lokasi dari yang terdekat.
      places.sort((a, b) => a.distanceInMeters.compareTo(b.distanceInMeters));

      return places;
    } on TimeoutException {
      throw const DropoffLocationException('Pencarian titik layanan terlalu lama. Silakan coba lagi.');
    } on http.ClientException {
      throw const DropoffLocationException('Tidak dapat terhubung ke layanan peta. Periksa koneksi internet.');
    } on FormatException {
      throw const DropoffLocationException('Server peta tidak mengirimkan data lokasi yang valid.');
    } on TypeError {
      throw const DropoffLocationException('Format data lokasi dari server tidak sesuai.');
    }
  }
}
