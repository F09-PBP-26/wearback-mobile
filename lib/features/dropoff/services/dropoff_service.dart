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
/// dari OpenStreetMap menggunakan Overpass API dan Nominatim.
class DropoffService {
  static const String _overpassUrl = 'https://overpass-api.de/api/interpreter';
  static const String _nominatimReverseUrl = 'https://nominatim.openstreetmap.org/reverse';
  static const String _nominatimSearchUrl = 'https://nominatim.openstreetmap.org/search';

  // HTTP client dapat diganti dengan MockClient saat testing.
  final http.Client _client;

  DropoffService({http.Client? client}) : _client = client ?? http.Client();

  void close() => _client.close();

  Future<String> reverseGeocode({required double latitude, required double longitude}) async {
    try {
      final response = await _client
          .get(
            Uri.parse(
              _nominatimReverseUrl,
            ).replace(queryParameters: {'format': 'jsonv2', 'lat': latitude.toString(), 'lon': longitude.toString()}),
            headers: const {'Accept': 'application/json', 'User-Agent': 'WearBackMobile/1.0'},
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) {
        throw const DropoffLocationException('Alamat tidak dapat dicari. Silakan masukkan alamat secara manual.');
      }

      final result = jsonDecode(utf8.decode(response.bodyBytes));
      if (result is! Map<String, dynamic> || result['display_name'] is! String) {
        throw const DropoffLocationException('Server peta tidak mengirimkan alamat yang valid.');
      }
      final displayName = (result['display_name'] as String).trim();
      if (displayName.isEmpty) {
        throw const DropoffLocationException('Alamat tidak ditemukan untuk titik ini.');
      }
      return displayName;
    } on DropoffLocationException {
      rethrow;
    } on TimeoutException {
      throw const DropoffLocationException('Pencarian alamat terlalu lama. Silakan masukkan alamat secara manual.');
    } on http.ClientException {
      throw const DropoffLocationException('Tidak dapat terhubung ke layanan peta. Periksa koneksi internet.');
    } on FormatException {
      throw const DropoffLocationException('Server peta tidak mengirimkan alamat yang valid.');
    }
  }

  /// Mencari lokasi atau alamat berdasarkan kata kunci menggunakan Nominatim.
  Future<List<DropoffPlace>> searchPlaces(String query, {double? latitude, double? longitude, int limit = 5}) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Kata kunci pencarian tidak boleh kosong.');
    }

    try {
      final response = await _client
          .get(
            Uri.parse(_nominatimSearchUrl)
                .replace(queryParameters: {'format': 'jsonv2', 'q': trimmed, 'limit': limit.toString()}),
            headers: const {'Accept': 'application/json', 'User-Agent': 'WearBackMobile/1.0'},
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) {
        throw const DropoffLocationException('Gagal mencari alamat. Silakan coba lagi.');
      }

      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! List) {
        throw const DropoffLocationException('Server peta tidak mengirimkan hasil pencarian yang valid.');
      }

      final places = <DropoffPlace>[];
      for (final rawItem in decoded) {
        if (rawItem is! Map) continue;
        final item = Map<String, dynamic>.from(rawItem);
        final placeLat = double.tryParse(item['lat']?.toString() ?? '');
        final placeLon = double.tryParse(item['lon']?.toString() ?? '');
        if (placeLat == null || placeLon == null) continue;

        final displayName = item['display_name']?.toString().trim() ?? '';
        final rawName = item['name']?.toString().trim() ?? '';
        final name = rawName.isNotEmpty
            ? rawName
            : (displayName.isNotEmpty ? displayName.split(',').first.trim() : 'Lokasi ditemukan');
        final address = displayName.isNotEmpty ? displayName : name;
        final id = item['place_id'] is int
            ? item['place_id'] as int
            : int.tryParse(item['place_id']?.toString() ?? '') ?? places.length + 1;
        final distance = (latitude != null && longitude != null)
            ? Geolocator.distanceBetween(latitude, longitude, placeLat, placeLon)
            : 0.0;

        places.add(
          DropoffPlace(
            id: id,
            name: name,
            latitude: placeLat,
            longitude: placeLon,
            address: address,
            distanceInMeters: distance,
          ),
        );
      }

      if (latitude != null && longitude != null) {
        places.sort((a, b) => a.distanceInMeters.compareTo(b.distanceInMeters));
      }
      return places;
    } on DropoffLocationException {
      rethrow;
    } on TimeoutException {
      throw const DropoffLocationException('Pencarian lokasi terlalu lama. Silakan coba lagi.');
    } on http.ClientException {
      throw const DropoffLocationException('Tidak dapat terhubung ke layanan peta. Periksa koneksi internet.');
    } on FormatException {
      throw const DropoffLocationException('Server peta tidak mengirimkan hasil pencarian yang valid.');
    } on TypeError {
      throw const DropoffLocationException('Format hasil pencarian lokasi tidak sesuai.');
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
        throw DropoffLocationException(
          'Gagal mengambil titik drop-off terdekat (HTTP ${response.statusCode}). Silakan coba lagi.',
        );
      }

      // Mengubah JSON response menjadi Map.
      final Map<String, dynamic> result = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;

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
    } on DropoffLocationException {
      rethrow;
    } on TimeoutException {
      throw const DropoffLocationException('Pencarian titik layanan terlalu lama. Silakan coba lagi.');
    } on http.ClientException {
      throw const DropoffLocationException('Tidak dapat terhubung ke layanan peta. Periksa koneksi internet.');
    } on FormatException {
      throw const DropoffLocationException('Server peta tidak mengirimkan data lokasi yang valid.');
    } on TypeError {
      throw const DropoffLocationException('Format data lokasi dari server tidak sesuai.');
    } catch (_) {
      throw const DropoffLocationException('Terjadi kesalahan saat mencari lokasi drop-off.');
    }
  }
}
