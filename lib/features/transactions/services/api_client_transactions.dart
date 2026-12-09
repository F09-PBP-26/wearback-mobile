import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:wearback_mobile/core/config/api_config.dart';
import 'package:wearback_mobile/core/config/api_http_client.dart';
import 'package:wearback_mobile/features/transactions/models/order.dart';

typedef TransactionHeadersProvider = FutureOr<Map<String, String>> Function();

class TransactionApiException implements Exception {
  const TransactionApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  bool get isAuthError => statusCode == 401 || statusCode == 403;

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
       _client = client ?? createApiHttpClient();

  final Uri endpoint;
  final http.Client _client;
  final TransactionHeadersProvider? headersProvider;
  final Duration timeout;

  Future<List<Order>> getTransactionHistory() async {
    final headers = <String, String>{'Accept': 'application/json', ...?await headersProvider?.call()};

    http.Response response;
    try {
      final request = http.Request('GET', endpoint)
        ..followRedirects = false
        ..headers.addAll(headers);
      final streamed = await _client.send(request).timeout(timeout);
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw const TransactionApiException('Koneksi terlalu lama. Silakan coba lagi.');
    } on http.ClientException {
      throw const TransactionApiException('Tidak dapat terhubung ke server. Periksa koneksi internet kamu.');
    }

    if (response.statusCode == 302 || response.statusCode == 401 || response.statusCode == 403) {
      throw TransactionApiException(
        'Silakan masuk terlebih dahulu untuk melihat riwayat transaksi.',
        statusCode: response.statusCode == 302 ? 401 : response.statusCode,
      );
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

  TransactionApiException _errorFromResponse(http.Response response, String fallback) {
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) {
        final detail = decoded['error']?.toString() ?? decoded['detail']?.toString() ?? decoded['message']?.toString();
        if (detail != null && detail.trim().isNotEmpty) {
          return TransactionApiException(detail.trim(), statusCode: response.statusCode);
        }
      }
    } on FormatException {
      // Halaman HTML atau respons non-JSON tidak ditampilkan mentah ke pengguna.
    }
    return TransactionApiException(fallback, statusCode: response.statusCode);
  }

  void close() {
    _client.close();
  }
}
