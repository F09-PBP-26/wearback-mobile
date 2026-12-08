
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:wearback_mobile/core/config/api_config.dart';
import 'package:wearback_mobile/features/transactions/models/cart.dart';

class CartApiClient {
  CartApiClient({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

  Map<String, String> _headers(String token) => {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': 'Token $token',
      };

  // GET: Mengambil seluruh item cart milik user.
  Future<List<CartItem>> fetchCart({
    required String token,
  }) async {
    final response = await _client.get(
      ApiConfig.resolveEndpoint('/api/v1/cart/'),
      headers: _headers(token),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'Gagal mengambil cart: '
        '${response.statusCode} - ${response.body}',
      );
    }

    final decoded = jsonDecode(response.body) as List<dynamic>;

    return decoded
        .map(
          (item) => CartItem.fromJson(
            item as Map<String, dynamic>,
          ),
        )
        .toList();
  }

  // POST: Menambahkan listing ke cart.
  Future<CartItem> addToCart({
    required String token,
    required int listingId,
    int quantity = 1,
  }) async {
    final response = await _client.post(
      ApiConfig.resolveEndpoint('/api/v1/cart/add/$listingId/'),
      headers: _headers(token),
      body: jsonEncode({'quantity': quantity}),
    );

    _ensureSuccess(response, 'Gagal menambahkan produk ke cart.');

    return CartItem.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  // DELETE: Menghapus item cart berdasarkan ID CartItem.
  Future<void> removeItem({
    required String token,
    required int cartId,
  }) async {
    final response = await _client.delete(
      ApiConfig.resolveEndpoint('/api/v1/cart/$cartId/'),
      headers: _headers(token),
    );

    _ensureSuccess(response, 'Gagal menghapus produk dari cart.');
  }

  // POST: Checkout item yang dipilih.
  Future<dynamic> checkout({
    required String token,
    required List<int> cartItemIds,
  }) async {
    final response = await _client.post(
      ApiConfig.resolveEndpoint('/api/v1/cart/checkout/'),
      headers: _headers(token),
      body: jsonEncode({
        'cart_item_ids': cartItemIds,
      }),
    );

    _ensureSuccess(response, 'Checkout gagal.');

    if (response.body.isEmpty) return null;

    return jsonDecode(response.body);
  }

  void _ensureSuccess(http.Response response, String message) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      var detail = response.body;

      try {
        final decoded = jsonDecode(response.body);

        if (decoded is Map) {
          detail = decoded['error']?.toString() ??
              decoded['detail']?.toString() ??
              decoded['message']?.toString() ??
              response.body;
        }
      } catch (_) {
        // Pertahankan response body jika bukan JSON.
      }

      throw Exception(
        '$message ${response.statusCode}: $detail',
      );
    }
  }

  Future<CartItem> updateItem({
    required String token,
    required int cartId,
    int? quantity,
    bool? selected,
  }) async {
    if (quantity == null && selected == null) {
      throw ArgumentError(
        'Minimal quantity atau selected harus diisi.',
      );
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
      headers: _headers(token),
      body: jsonEncode(body),
    );

    _ensureSuccess(response, 'Gagal memperbarui cart.');

    return CartItem.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  void close() {
    _client.close();
  }
}