import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:wearback_mobile/core/config/api_config.dart';
import 'package:wearback_mobile/core/config/api_http_client.dart';
import 'package:wearback_mobile/features/transactions/models/cart.dart';
import 'package:wearback_mobile/features/transactions/services/api_client_transactions.dart';

class CartApiClient {
  CartApiClient({Uri? endpoint, http.Client? client, this.headersProvider, this.timeout = const Duration(seconds: 15)})
    : endpoint = endpoint ?? ApiConfig.cartEndpoint,
      _client = client ?? createApiHttpClient();

  final Uri endpoint;
  final http.Client _client;
  final TransactionHeadersProvider? headersProvider;
  final Duration timeout;

  Future<Map<String, String>> _headers(String method, Uri uri, {bool hasBody = false}) async {
    final authHeaders = await headersProvider?.call() ?? const <String, String>{};
    final requestHeaders = Map<String, String>.of(authHeaders);
    if (kIsWeb) requestHeaders.remove('Cookie');
    return {
      ...requestHeaders,
      'Accept': 'application/json',
      if (hasBody) 'Content-Type': 'application/json',
      if (!kIsWeb && method != 'GET') 'Referer': uri.toString(),
    };
  }

  Future<http.Response> _send(String method, Uri uri, {Map<String, dynamic>? body}) async {
    final headers = await _headers(method, uri, hasBody: body != null);
    try {
      final request = http.Request(method, uri)
        ..followRedirects = false
        ..headers.addAll(headers);
      if (body != null) {
        request.body = jsonEncode(body);
      }
      final response = await (() async {
        final streamed = await _client.send(request);
        return http.Response.fromStream(streamed);
      })().timeout(timeout);
      return response;
    } on TimeoutException {
      throw const TransactionApiException('Koneksi terlalu lama. Silakan coba lagi.');
    } on http.ClientException {
      throw const TransactionApiException('Tidak dapat terhubung ke server. Periksa koneksi internet kamu.');
    }
  }

  Uri _resolve(String path) {
    final base = endpoint.path.endsWith('/') ? endpoint : endpoint.replace(path: '${endpoint.path}/');
    return base.resolve(path);
  }

  Future<List<CartItem>> fetchCart() async {
    final response = await _send('GET', endpoint);
    _ensureSuccess(response, 'Gagal memuat keranjang.');

    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! List) {
        throw const TransactionApiException('Format data keranjang tidak sesuai.');
      }
      return decoded.map((item) => CartItem.fromJson(Map<String, dynamic>.from(item as Map))).toList();
    } on TransactionApiException {
      rethrow;
    } on FormatException {
      throw const TransactionApiException('Server tidak mengirimkan data keranjang yang valid.');
    } on TypeError {
      throw const TransactionApiException('Format data keranjang tidak sesuai.');
    }
  }

  Future<CartItem> addToCart({required int listingId, int quantity = 1}) async {
    final response = await _send('POST', _resolve('add/$listingId/'), body: {'quantity': quantity});
    _ensureSuccess(response, 'Gagal menambahkan produk ke keranjang.');
    return _decodeCartItem(response);
  }

  Future<void> removeItem({required int cartId}) async {
    final response = await _send('DELETE', _resolve('$cartId/'));
    _ensureSuccess(response, 'Gagal menghapus produk dari keranjang.');
  }

  Future<dynamic> checkout({required List<int> cartItemIds}) async {
    final response = await _send('POST', _resolve('checkout/'), body: {'cart_item_ids': cartItemIds});
    _ensureSuccess(response, 'Checkout gagal. Silakan coba lagi.');

    if (response.bodyBytes.isEmpty) return null;
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const TransactionApiException('Server tidak mengirimkan respons checkout yang valid.');
    }
  }

  Future<CartItem> updateItem({required int cartId, int? quantity, bool? selected}) async {
    if (quantity == null && selected == null) {
      throw ArgumentError('Minimal jumlah atau status pilih harus diisi.');
    }
    if (quantity != null && quantity < 1) {
      throw ArgumentError('Jumlah minimal 1.');
    }

    final body = <String, dynamic>{'quantity': ?quantity, 'selected': ?selected};

    final response = await _send('PATCH', _resolve('update/$cartId/'), body: body);
    _ensureSuccess(response, 'Gagal memperbarui keranjang.');
    return _decodeCartItem(response);
  }

  CartItem _decodeCartItem(http.Response response) {
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map) {
        throw const TransactionApiException('Format data keranjang tidak sesuai.');
      }
      return CartItem.fromJson(Map<String, dynamic>.from(decoded));
    } on TransactionApiException {
      rethrow;
    } on FormatException {
      throw const TransactionApiException('Server tidak mengirimkan data keranjang yang valid.');
    } on TypeError {
      throw const TransactionApiException('Format data keranjang tidak sesuai.');
    }
  }

  void _ensureSuccess(http.Response response, String fallback) {
    if (response.statusCode == 302 || response.statusCode == 401) {
      throw const TransactionApiException(
        'Silakan masuk terlebih dahulu untuk mengakses keranjang.',
        statusCode: 401,
        isAuthError: true,
      );
    }

    if (response.statusCode >= 200 && response.statusCode < 300) return;

    String? detail;
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) {
        final raw = decoded['error']?.toString() ?? decoded['detail']?.toString() ?? decoded['message']?.toString();
        if (raw != null && raw.trim().isNotEmpty) {
          detail = raw.trim();
        } else {
          final errorsSource = decoded['errors'] is Map<String, dynamic>
              ? decoded['errors'] as Map<String, dynamic>
              : decoded;
          for (final entry in errorsSource.entries) {
            if (entry.key == 'status') continue;
            final value = entry.value;
            final candidate = value is List && value.isNotEmpty ? value.first?.toString() : value?.toString();
            if (candidate != null && candidate.trim().isNotEmpty) {
              detail = candidate.trim();
              break;
            }
          }
        }
      }
    } on FormatException {
      // Abaikan body HTML agar tidak tampil mentah ke pengguna.
    }

    if (response.statusCode == 403) {
      if (detail != null) {
        final lower = detail.toLowerCase();
        if (!lower.contains('authentication credentials') &&
            !lower.contains('csrf') &&
            !lower.contains('not authenticated')) {
          throw TransactionApiException(detail, statusCode: 403, isAuthError: false);
        }
      }
      throw const TransactionApiException(
        'Silakan masuk terlebih dahulu untuk mengakses keranjang.',
        statusCode: 403,
        isAuthError: true,
      );
    }

    throw TransactionApiException(detail ?? fallback, statusCode: response.statusCode);
  }

  void close() {
    _client.close();
  }
}
