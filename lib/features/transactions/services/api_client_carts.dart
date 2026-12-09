import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:wearback_mobile/core/config/api_config.dart';
import 'package:wearback_mobile/features/transactions/models/cart.dart';

typedef CartHeadersProvider = FutureOr<Map<String, String>> Function();

class CartApiClient {
  CartApiClient({http.Client? client, required this.headersProvider}) : _client = client ?? http.Client();

  final http.Client _client;
  final CartHeadersProvider headersProvider;

  Future<Map<String, String>> _headers() async {
    final authHeaders = await headersProvider();

    return {'Accept': 'application/json', 'Content-Type': 'application/json', ...authHeaders};
  }

  // GET: Mengambil seluruh item cart milik user.
  Future<List<CartItem>> fetchCart() async {
    final response = await _client.get(ApiConfig.resolveEndpoint('/api/v1/cart/'), headers: await _headers());

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'Gagal mengambil cart: '
        '${response.statusCode} - ${response.body}',
      );
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;

    return decoded.map((item) => CartItem.fromJson(item as Map<String, dynamic>)).toList();
  }

  // POST: Menambahkan listing ke cart.
  Future<CartItem> addToCart({required int listingId, int quantity = 1}) async {
    final response = await _client.post(
      ApiConfig.resolveEndpoint('/api/v1/cart/add/$listingId/'),
      headers: await _headers(),
      body: jsonEncode({'quantity': quantity}),
    );

    _ensureSuccess(response, 'Gagal menambahkan produk ke cart.');

    return CartItem.fromJson(jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>);
  }

  // DELETE: Menghapus item cart berdasarkan ID CartItem.
  Future<void> removeItem({required int cartId}) async {
    final response = await _client.delete(
      ApiConfig.resolveEndpoint('/api/v1/cart/$cartId/'),
      headers: await _headers(),
    );

    _ensureSuccess(response, 'Gagal menghapus produk dari cart.');
  }

  // POST: Checkout item yang dipilih.
  Future<dynamic> checkout({required List<int> cartItemIds}) async {
    final response = await _client.post(
      ApiConfig.resolveEndpoint('/api/v1/cart/checkout/'),
      headers: await _headers(),
      body: jsonEncode({'cart_item_ids': cartItemIds}),
    );

    _ensureSuccess(response, 'Checkout gagal.');

    if (response.body.isEmpty) return null;

    return jsonDecode(utf8.decode(response.bodyBytes));
  }

  // PATCH: Memperbarui quantity atau selected.
  Future<CartItem> updateItem({required int cartId, int? quantity, bool? selected}) async {
    if (quantity == null && selected == null) {
      throw ArgumentError('Minimal quantity atau selected harus diisi.');
    }

    if (quantity != null && quantity < 1) {
      throw ArgumentError('Quantity minimal 1.');
    }

    final body = <String, dynamic>{};

    if (quantity != null) {
      body['quantity'] = quantity;
    }

    if (selected != null) {
      body['selected'] = selected;
    }

    final response = await _client.patch(
      ApiConfig.resolveEndpoint('/api/v1/cart/update/$cartId/'),
      headers: await _headers(),
      body: jsonEncode(body),
    );

    _ensureSuccess(response, 'Gagal memperbarui cart.');

    return CartItem.fromJson(jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>);
  }

  void _ensureSuccess(http.Response response, String message) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      var detail = response.body;

      try {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));

        if (decoded is Map) {
          detail =
              decoded['error']?.toString() ??
              decoded['detail']?.toString() ??
              decoded['message']?.toString() ??
              response.body;
        }
      } catch (_) {
        // Pertahankan response body jika bukan JSON.
      }

      throw Exception('$message ${response.statusCode}: $detail');
    }
  }

  void close() {
    _client.close();
  }
}
