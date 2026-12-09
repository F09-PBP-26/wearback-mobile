import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:wearback_mobile/core/config/api_config.dart';
import 'package:wearback_mobile/core/network/authenticated_session.dart';
import 'package:wearback_mobile/features/dropoff/models/saved_dropoff.dart';

class DropoffApiException implements Exception {
  const DropoffApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class DropoffApiService {
  DropoffApiService({required this.session, Uri? endpoint, this.timeout = const Duration(seconds: 10)})
    : endpoint = endpoint ?? ApiConfig.dropoffEndpoint;

  final AuthenticatedSession session;
  final Uri endpoint;
  final Duration timeout;

  Future<List<SavedDropoff>> fetchSavedDropoffs() async {
    final response = await _request(() => session.get(endpoint).timeout(timeout));
    _ensureSuccess(response, 'Gagal memuat alamat drop-off.', acceptedStatuses: const {200});

    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! List) {
        throw const DropoffApiException('Format daftar alamat dari server tidak sesuai.');
      }
      return decoded
          .map((item) => SavedDropoff.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList(growable: false);
    } on DropoffApiException {
      rethrow;
    } on FormatException {
      throw const DropoffApiException('Server tidak mengirimkan daftar alamat yang valid.');
    } on TypeError {
      throw const DropoffApiException('Format daftar alamat dari server tidak sesuai.');
    }
  }

  Future<void> saveDropoff({
    required String name,
    required String address,
    required double latitude,
    required double longitude,
  }) async {
    final response = await _request(
      () => session
          .postJson(endpoint, body: {'name': name, 'address': address, 'latitude': latitude, 'longitude': longitude})
          .timeout(timeout),
    );
    _ensureSuccess(response, 'Gagal menyimpan alamat drop-off.', acceptedStatuses: const {200, 201});
  }

  Future<void> deleteDropoff(int id) async {
    final response = await _request(() => session.delete(_detailUri(id)).timeout(timeout));
    _ensureSuccess(
      response,
      'Gagal menghapus alamat drop-off.',
      acceptedStatuses: const {200, 204},
      notFoundMessage: 'Alamat drop-off tidak ditemukan atau sudah dihapus.',
    );
  }

  Uri _detailUri(int id) {
    final base = endpoint.path.endsWith('/') ? endpoint : endpoint.replace(path: '${endpoint.path}/');
    return base.resolve('$id/');
  }

  Future<http.Response> _request(Future<http.Response> Function() send) async {
    try {
      return await send();
    } on AuthenticatedRequestException catch (error) {
      throw DropoffApiException(error.message, statusCode: error.statusCode);
    } on TimeoutException {
      throw const DropoffApiException('Koneksi terlalu lama. Silakan coba lagi.');
    }
  }

  void _ensureSuccess(
    http.Response response,
    String fallback, {
    required Set<int> acceptedStatuses,
    String? notFoundMessage,
  }) {
    if (acceptedStatuses.contains(response.statusCode)) return;
    if (response.statusCode == 404) {
      throw DropoffApiException(
        notFoundMessage ??
            'Endpoint penyimpanan alamat belum tersedia di server (404). Pastikan API Django sudah diperbarui.',
        statusCode: response.statusCode,
      );
    }
    if (response.statusCode == 302 || response.statusCode == 401 || response.statusCode == 403) {
      throw DropoffApiException(
        'Sesi berakhir atau belum login. Silakan masuk untuk mengakses alamat drop-off.',
        statusCode: response.statusCode == 302 ? 401 : response.statusCode,
      );
    }
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) {
        final detail = decoded['detail']?.toString() ?? decoded['message']?.toString();
        if (detail != null && detail.trim().isNotEmpty) {
          throw DropoffApiException(detail.trim(), statusCode: response.statusCode);
        }
        for (final value in decoded.values) {
          final first = value is List && value.isNotEmpty ? value.first?.toString() : value?.toString();
          if (first != null && first.trim().isNotEmpty) {
            throw DropoffApiException(first.trim(), statusCode: response.statusCode);
          }
        }
      }
    } on FormatException {
      // Abaikan halaman HTML dari server agar tidak ditampilkan mentah.
    }
    throw DropoffApiException(fallback, statusCode: response.statusCode);
  }
}
