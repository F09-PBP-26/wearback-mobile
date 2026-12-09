import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:wearback_mobile/core/config/api_config.dart';
import 'package:wearback_mobile/core/config/api_http_client.dart';
import 'package:wearback_mobile/features/transactions/models/order.dart';
import 'package:wearback_mobile/features/transactions/services/transaction_form_poster.dart';

typedef TransactionHeadersProvider = FutureOr<Map<String, String>> Function();

class TransactionApiException implements Exception {
  const TransactionApiException(this.message, {this.statusCode, bool? isAuthError})
    : isAuthError = isAuthError ?? (statusCode == 401 || statusCode == 403);

  final String message;
  final int? statusCode;
  final bool isAuthError;

  @override
  String toString() => message;
}

class TransactionService {
  TransactionService({
    Uri? endpoint,
    http.Client? client,
    this.headersProvider,
    this.timeout = const Duration(seconds: 15),
  }) : endpoint = endpoint ?? ApiConfig.transactionsHistoryEndpoint,
       _usesCustomClient = client != null,
       _client = client ?? createApiHttpClient();

  final Uri endpoint;
  final bool _usesCustomClient;
  final http.Client _client;
  final TransactionHeadersProvider? headersProvider;
  final Duration timeout;

  Future<List<Order>> getTransactionHistory() async {
    final authHeaders = await headersProvider?.call() ?? const <String, String>{};
    final requestHeaders = Map<String, String>.of(authHeaders);
    if (kIsWeb) requestHeaders.remove('Cookie');
    final headers = <String, String>{...requestHeaders, 'Accept': 'application/json'};

    http.Response response;
    try {
      final request = http.Request('GET', endpoint)
        ..followRedirects = false
        ..headers.addAll(headers);
      response = await (() async {
        final streamed = await _client.send(request);
        return http.Response.fromStream(streamed);
      })().timeout(timeout);
    } on TimeoutException {
      throw const TransactionApiException('Koneksi terlalu lama. Silakan coba lagi.');
    } on http.ClientException {
      throw const TransactionApiException('Tidak dapat terhubung ke server. Periksa koneksi internet kamu.');
    }

    if (response.statusCode == 302 || response.statusCode == 401) {
      throw const TransactionApiException(
        'Silakan masuk terlebih dahulu untuk melihat riwayat transaksi.',
        statusCode: 401,
        isAuthError: true,
      );
    }

    if (response.statusCode == 403) {
      throw _forbiddenError(response, 'Silakan masuk terlebih dahulu untuk melihat riwayat transaksi.');
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _errorFromResponse(response, 'Gagal memuat riwayat transaksi.');
    }

    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! List) {
        throw const TransactionApiException('Format data riwayat transaksi tidak sesuai.');
      }
      return decoded.map((item) => Order.fromJson(Map<String, dynamic>.from(item as Map))).toList();
    } on TransactionApiException {
      rethrow;
    } on FormatException {
      throw const TransactionApiException('Server tidak mengirimkan data riwayat transaksi yang valid.');
    } on TypeError {
      throw const TransactionApiException('Format data riwayat transaksi tidak sesuai.');
    }
  }

  /// Menyelesaikan pembayaran demo untuk pesanan berstatus `ongoing`.
  /// Jika pesanan belum memiliki lokasi drop-off, otomatis menggunakan alamat
  /// drop-off tersimpan pengguna (atau fallback Jakarta) sebelum membayar.
  Future<void> instaPayOrder(Order order) async {
    if (order.dropoffLocation == null || order.dropoffLocation!.trim().isEmpty) {
      final location = await _resolveDefaultDropoff();
      final dropoffUri = ApiConfig.transactionDropoffEndpoint(order.pk);
      final dropoffResponse = await _postForm(
        dropoffUri,
        fields: {
          'address': location.address,
          'latitude': location.latitude.toStringAsFixed(6),
          'longitude': location.longitude.toStringAsFixed(6),
        },
      );
      _ensureFormSuccess(dropoffResponse, 'Gagal menyimpan lokasi drop-off pesanan.');
    }

    final payUri = ApiConfig.transactionPayEndpoint(order.pk);
    final payResponse = await _postForm(payUri);
    _ensureFormSuccess(payResponse, 'Gagal memproses pembayaran demo.');
  }

  Future<({String address, double latitude, double longitude})> _resolveDefaultDropoff() async {
    const fallback = (address: 'Lokasi Drop-off WearBack, Jakarta', latitude: -6.2, longitude: 106.816666);
    try {
      final authHeaders = await headersProvider?.call() ?? const <String, String>{};
      final requestHeaders = Map<String, String>.of(authHeaders);
      if (kIsWeb) requestHeaders.remove('Cookie');
      final request = http.Request('GET', ApiConfig.dropoffEndpoint)
        ..followRedirects = false
        ..headers.addAll({...requestHeaders, 'Accept': 'application/json'});
      final response = await (() async {
        final streamed = await _client.send(request);
        return http.Response.fromStream(streamed);
      })().timeout(timeout);
      if (response.statusCode != 200) return fallback;
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is List && decoded.isNotEmpty && decoded.first is Map) {
        final first = Map<String, dynamic>.from(decoded.first as Map);
        final address = first['address']?.toString().trim() ?? '';
        final lat = first['latitude'];
        final lon = first['longitude'];
        if (address.isNotEmpty && lat is num && lon is num) {
          return (address: address, latitude: lat.toDouble(), longitude: lon.toDouble());
        }
      }
    } catch (_) {
      // Gunakan lokasi fallback jika daftar drop-off tersimpan tidak tersedia.
    }
    return fallback;
  }

  Future<http.Response> _postForm(Uri uri, {Map<String, String> fields = const {}}) async {
    final authHeaders = await headersProvider?.call() ?? const <String, String>{};
    final requestHeaders = Map<String, String>.of(authHeaders);
    if (kIsWeb) requestHeaders.remove('Cookie');
    try {
      final formHeaders = {
        ...requestHeaders,
        'Accept': 'text/html,application/json',
        'Content-Type': 'application/x-www-form-urlencoded; charset=utf-8',
        if (!kIsWeb) 'Referer': uri.toString(),
      };
      if (kIsWeb && !_usesCustomClient) {
        return await postTransactionForm(uri: uri, headers: formHeaders, fields: fields, timeout: timeout);
      }
      final request = http.Request('POST', uri)
        ..followRedirects = false
        ..headers.addAll(formHeaders)
        ..bodyFields = fields;
      return await (() async {
        final streamed = await _client.send(request);
        return http.Response.fromStream(streamed);
      })().timeout(timeout);
    } on TimeoutException {
      throw const TransactionApiException('Koneksi terlalu lama. Silakan coba lagi.');
    } on http.ClientException {
      throw const TransactionApiException('Tidak dapat terhubung ke server. Periksa koneksi internet kamu.');
    }
  }

  void _ensureFormSuccess(http.Response response, String fallback) {
    final location = response.headers['location']?.toLowerCase() ?? '';
    if (response.statusCode == 401 || (response.statusCode == 302 && location.contains('login'))) {
      throw const TransactionApiException(
        'Sesi login berakhir. Silakan masuk kembali untuk melanjutkan pembayaran.',
        statusCode: 401,
        isAuthError: true,
      );
    }
    if (response.statusCode == 403) {
      throw _forbiddenError(response, 'Sesi login berakhir. Silakan masuk kembali untuk melanjutkan pembayaran.');
    }
    if (response.statusCode == 302 || (response.statusCode >= 200 && response.statusCode < 300)) {
      return;
    }
    throw _errorFromResponse(response, fallback);
  }

  TransactionApiException _forbiddenError(http.Response response, String authFallback) {
    final detail = _extractDetail(response);
    if (detail != null) {
      final lower = detail.toLowerCase();
      if (!lower.contains('authentication credentials') &&
          !lower.contains('csrf') &&
          !lower.contains('not authenticated')) {
        return TransactionApiException(detail, statusCode: 403, isAuthError: false);
      }
    }
    return TransactionApiException(authFallback, statusCode: 403, isAuthError: true);
  }

  String? _extractDetail(http.Response response) {
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) {
        final detail = decoded['error']?.toString() ?? decoded['detail']?.toString() ?? decoded['message']?.toString();
        if (detail != null && detail.trim().isNotEmpty) {
          return detail.trim();
        }
      }
    } on FormatException {
      // Halaman HTML atau respons non-JSON tidak ditampilkan mentah ke pengguna.
    }
    return null;
  }

  TransactionApiException _errorFromResponse(http.Response response, String fallback) {
    final detail = _extractDetail(response);
    return TransactionApiException(detail ?? fallback, statusCode: response.statusCode);
  }

  void close() {
    _client.close();
  }
}
