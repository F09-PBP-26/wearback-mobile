import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:wearback_mobile/core/config/api_http_client.dart';
import 'package:wearback_mobile/features/listings/models/listing.dart';

typedef ListingHeadersProvider = FutureOr<Map<String, String>> Function();

class ListingApiException implements Exception {
  final String message;
  final int? statusCode;
  final Map<String, List<String>> fieldErrors;
  final bool isAuthError;

  const ListingApiException(this.message, {this.statusCode, this.fieldErrors = const {}, this.isAuthError = false});

  @override
  String toString() => message;
}

/// Calls the Django Listings API. The auth module supplies Cookie and
/// X-CSRFToken through [headersProvider] when a user is signed in.
class ListingApiClient {
  final Uri listEndpoint;
  final http.Client _client;
  final ListingHeadersProvider? headersProvider;
  final Duration timeout;

  ListingApiClient({
    required this.listEndpoint,
    http.Client? client,
    this.headersProvider,
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? createApiHttpClient();

  void close() => _client.close();

  Future<ListingPage> fetchListings({int page = 1, ListingFilter filter = const ListingFilter()}) async {
    if (page < 1) throw ArgumentError.value(page, 'page');
    final uri = listEndpoint.replace(queryParameters: filter.toQueryParameters(page: page));
    final data = await _send('GET', uri, expectedStatus: 200);
    return _parsePage(data);
  }

  Future<Listing> fetchListing(int id) async {
    final data = await _send('GET', _detailUri(id), expectedStatus: 200);
    return _parseListing(data);
  }

  Future<Listing> createListing(ListingInput input) async {
    final data = await _send('POST', listEndpoint, body: input.toJson(), expectedStatus: 201);
    return _parseListing(data);
  }

  Future<Listing> updateListing(int id, ListingInput input) async {
    final data = await _send('PATCH', _detailUri(id), body: input.toJson(), expectedStatus: 200);
    return _parseListing(data);
  }

  Future<void> deleteListing(int id) async {
    await _send('DELETE', _detailUri(id), expectedStatus: 204);
  }

  Uri _detailUri(int id) {
    if (id < 1) throw ArgumentError.value(id, 'id');
    return listEndpoint.resolve('$id/');
  }

  ListingPage _parsePage(dynamic data) {
    try {
      return ListingPage.fromJson(data as Map<String, dynamic>);
    } on FormatException {
      throw const ListingApiException('Format data listing tidak sesuai.');
    } on TypeError {
      throw const ListingApiException('Format data listing tidak sesuai.');
    }
  }

  Listing _parseListing(dynamic data) {
    try {
      return Listing.fromJson(data as Map<String, dynamic>);
    } on FormatException {
      throw const ListingApiException('Format data listing tidak sesuai.');
    } on TypeError {
      throw const ListingApiException('Format data listing tidak sesuai.');
    }
  }

  Future<dynamic> _send(String method, Uri uri, {Map<String, dynamic>? body, required int expectedStatus}) async {
    try {
      final authHeaders = await headersProvider?.call() ?? <String, String>{};
      final requestHeaders = Map<String, String>.of(authHeaders);
      if (kIsWeb) requestHeaders.remove('Cookie');
      final request = http.Request(method, uri)
        ..followRedirects = false
        ..headers.addAll({
          ...requestHeaders,
          'Accept': 'application/json',
          if (body != null) 'Content-Type': 'application/json',
          if (!kIsWeb && method != 'GET') 'Referer': uri.toString(),
        });
      if (body != null) request.body = jsonEncode(body);

      final response = await (() async {
        final streamed = await _client.send(request);
        return http.Response.fromStream(streamed);
      })().timeout(timeout);

      if (response.statusCode != expectedStatus) {
        throw _responseError(response);
      }
      if (expectedStatus == 204) return null;
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on ListingApiException {
      rethrow;
    } on TimeoutException {
      throw const ListingApiException('Koneksi terlalu lama. Silakan coba lagi.');
    } on FormatException {
      throw const ListingApiException('Format data listing tidak sesuai.');
    } on http.ClientException {
      throw const ListingApiException('Tidak dapat terhubung. Periksa koneksi kamu.');
    }
  }

  ListingApiException _responseError(http.Response response) {
    final status = response.statusCode;
    const authExpiredMessage = 'Sesi login tidak valid atau telah berakhir. Silakan masuk kembali.';
    final fallback = switch (status) {
      302 || 401 || 403 => authExpiredMessage,
      404 => 'Listing tidak ditemukan atau tidak dapat diakses.',
      409 => 'Listing tidak dapat diubah saat ini.',
      _ => 'Permintaan listing gagal. Coba lagi.',
    };
    try {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is Map<String, dynamic>) {
        if (status == 302 || status == 401) {
          return ListingApiException(authExpiredMessage, statusCode: status, isAuthError: true);
        }
        final detail = data['detail']?.toString();
        if (status == 403) {
          final isPermissionOnly = detail != null && detail.toLowerCase().contains('permission');
          if (isPermissionOnly) {
            return ListingApiException('Kamu tidak memiliki izin untuk mengelola listing ini.', statusCode: status);
          }
          return ListingApiException(authExpiredMessage, statusCode: status, isAuthError: true);
        }
        final errors = <String, List<String>>{};
        for (final entry in data.entries) {
          if (entry.key == 'detail') continue;
          if (entry.value is List) {
            errors[entry.key] = (entry.value as List).map((item) => item.toString()).toList();
          } else {
            errors[entry.key] = [entry.value.toString()];
          }
        }
        return ListingApiException(detail ?? fallback, statusCode: status, fieldErrors: errors);
      }
    } on FormatException {
      // A redirect or an HTML error page is not a successful JSON response.
    }
    return ListingApiException(
      fallback,
      statusCode: status,
      isAuthError: status == 302 || status == 401 || status == 403,
    );
  }
}
