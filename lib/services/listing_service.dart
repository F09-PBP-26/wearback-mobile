import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/listing.dart';

typedef ListingHeadersProvider = FutureOr<Map<String, String>> Function();

class ListingApiException implements Exception {
  final String message;
  final int? statusCode;
  final Map<String, List<String>> fieldErrors;

  const ListingApiException(
    this.message, {
    this.statusCode,
    this.fieldErrors = const {},
  });

  @override
  String toString() => message;
}

/// Calls the Django Listings API. The auth module supplies Cookie and
/// X-CSRFToken through [headersProvider] when a user is signed in.
class ListingApiClient {
  final Uri listEndpoint;
  final http.Client _client;
  final bool _ownsClient;
  final ListingHeadersProvider? headersProvider;
  final Duration timeout;

  ListingApiClient({
    required this.listEndpoint,
    http.Client? client,
    this.headersProvider,
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null {
    if (!['http', 'https'].contains(listEndpoint.scheme) ||
        listEndpoint.host.isEmpty ||
        !listEndpoint.path.endsWith('/') ||
        listEndpoint.hasQuery ||
        listEndpoint.hasFragment) {
      throw ArgumentError.value(listEndpoint, 'listEndpoint');
    }
  }

  /// Close only the HTTP client created by this instance.
  void close() {
    if (_ownsClient) _client.close();
  }

  Future<ListingPage> fetchListings({int page = 1}) async {
    if (page < 1) throw ArgumentError.value(page, 'page');
    final uri = listEndpoint.replace(queryParameters: {'page': '$page'});
    final data = await _send('GET', uri, expectedStatus: 200);
    return _parse(() => ListingPage.fromJson(data as Map<String, dynamic>));
  }

  Future<Listing> fetchListing(int id) async {
    final data = await _send('GET', _detailUri(id), expectedStatus: 200);
    return _parse(() => Listing.fromJson(data as Map<String, dynamic>));
  }

  Future<Listing> createListing(ListingInput input) async {
    final data = await _send(
      'POST',
      listEndpoint,
      body: input.toJson(),
      expectedStatus: 201,
    );
    return _parse(() => Listing.fromJson(data as Map<String, dynamic>));
  }

  Future<Listing> updateListing(int id, ListingInput input) async {
    final data = await _send(
      'PATCH',
      _detailUri(id),
      body: input.toJson(),
      expectedStatus: 200,
    );
    return _parse(() => Listing.fromJson(data as Map<String, dynamic>));
  }

  Future<void> deleteListing(int id) async {
    await _send('DELETE', _detailUri(id), expectedStatus: 204);
  }

  Uri _detailUri(int id) {
    if (id < 1) throw ArgumentError.value(id, 'id');
    return listEndpoint.resolve('$id/');
  }

  T _parse<T>(T Function() parse) {
    try {
      return parse();
    } on FormatException {
      throw const ListingApiException('Format data listing tidak sesuai.');
    } on TypeError {
      throw const ListingApiException('Format data listing tidak sesuai.');
    }
  }

  Future<dynamic> _send(
    String method,
    Uri uri, {
    Map<String, dynamic>? body,
    required int expectedStatus,
  }) async {
    try {
      final authHeaders = await headersProvider?.call() ?? <String, String>{};
      final request = http.Request(method, uri)
        ..followRedirects = false
        ..headers.addAll({
          ...authHeaders,
          'Accept': 'application/json',
          if (body != null) 'Content-Type': 'application/json',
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
      throw const ListingApiException(
        'Koneksi terlalu lama. Silakan coba lagi.',
      );
    } on FormatException {
      throw const ListingApiException('Format data listing tidak sesuai.');
    } on http.ClientException {
      throw const ListingApiException(
        'Tidak dapat terhubung. Periksa koneksi kamu.',
      );
    }
  }

  ListingApiException _responseError(http.Response response) {
    final status = response.statusCode;
    final fallback = switch (status) {
      401 || 403 => 'Silakan login untuk mengelola listing.',
      404 => 'Listing tidak ditemukan atau tidak dapat diakses.',
      409 => 'Listing tidak dapat diubah saat ini.',
      _ => 'Permintaan listing gagal. Coba lagi.',
    };
    try {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is Map<String, dynamic>) {
        final errors = <String, List<String>>{};
        for (final entry in data.entries) {
          if (entry.key == 'detail') continue;
          if (entry.value is List) {
            errors[entry.key] = (entry.value as List)
                .map((item) => item.toString())
                .toList();
          } else {
            errors[entry.key] = [entry.value.toString()];
          }
        }
        return ListingApiException(
          data['detail']?.toString() ?? fallback,
          statusCode: status,
          fieldErrors: errors,
        );
      }
    } on FormatException {
      // A redirect or an HTML error page is not a successful JSON response.
    }
    return ListingApiException(fallback, statusCode: status);
  }
}
