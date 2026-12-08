import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:wearback_mobile/core/config/api_config.dart';
import 'package:wearback_mobile/core/config/api_http_client.dart';
import 'package:wearback_mobile/features/auctions/models/auction.dart';

typedef AuctionHeadersProvider = FutureOr<Map<String, String>> Function();

class AuctionApiException implements Exception {
  final String message;
  final int? statusCode;
  final Map<String, List<String>> fieldErrors;

  const AuctionApiException(this.message, {this.statusCode, this.fieldErrors = const {}});

  @override
  String toString() => message;
}

class AuctionApiClient {
  final Uri endpoint;
  final http.Client _client;
  final AuctionHeadersProvider? headersProvider;
  final Duration timeout;

  AuctionApiClient({
    Uri? endpoint,
    http.Client? client,
    this.headersProvider,
    this.timeout = const Duration(seconds: 15),
  }) : endpoint = endpoint ?? ApiConfig.auctionsEndpoint,
       _client = client ?? createApiHttpClient();

  void close() => _client.close();

  Future<AuctionPage> fetchAuctions({
    int page = 1,
    String search = '',
    String? category,
    String ordering = 'ending_soon',
  }) async {
    if (page < 1) throw ArgumentError.value(page, 'page');
    final params = <String, String>{'page': '$page', 'ordering': ordering};
    if (search.trim().isNotEmpty) params['search'] = search.trim();
    if (category != null && category.isNotEmpty) params['category'] = category;
    final data = await _send('GET', endpoint.replace(queryParameters: params), expectedStatus: 200);
    try {
      return AuctionPage.fromJson(data as Map<String, dynamic>);
    } on TypeError {
      throw const AuctionApiException('Format data lelang tidak sesuai.');
    } on FormatException {
      throw const AuctionApiException('Format data lelang tidak sesuai.');
    }
  }

  Future<AuctionListing> fetchAuction(int id) async {
    final data = await _send('GET', _detailUri(id), expectedStatus: 200);
    return _parseAuction(data);
  }

  Future<AuctionActionResult> submitBid(int id, String amount) async {
    final data = await _send('POST', _actionUri(id, 'bid/'), body: {'amount': amount.trim()}, expectedStatus: 201);
    return _parseAction(data);
  }

  Future<AuctionPage> fetchSellerAuctions({int page = 1}) =>
      _fetchPage(_pageUri(_actionUri(null, 'seller-auctions/'), page));

  Future<List<AuctionBid>> fetchMyBidRecords() async {
    final bids = <AuctionBid>[];
    for (var page = 1; ; page++) {
      final data = await _send('GET', _pageUri(_actionUri(null, 'my-bids/'), page), expectedStatus: 200);
      try {
        final response = data as Map<String, dynamic>;
        bids.addAll(
          (response['results'] as List<dynamic>).map((item) => AuctionBid.fromJson(item as Map<String, dynamic>)),
        );
        if (response['next'] == null) return bids;
      } on TypeError {
        throw const AuctionApiException('Format riwayat penawaran tidak sesuai.');
      } on FormatException {
        throw const AuctionApiException('Format riwayat penawaran tidak sesuai.');
      }
    }
  }

  Future<List<AuctionListing>> fetchAllSellerAuctions() async {
    final auctions = <AuctionListing>[];
    for (var page = 1; ; page++) {
      final result = await fetchSellerAuctions(page: page);
      auctions.addAll(result.auctions);
      if (!result.hasNext) return auctions;
    }
  }

  Future<AuctionActionResult> decideOffer(int listingId, int bidId, {required bool approve}) async {
    final data = await _send(
      'POST',
      _actionUri(listingId, 'offers/$bidId/decision/'),
      body: {'decision': approve ? 'approve' : 'reject'},
      expectedStatus: 200,
    );
    return _parseAction(data);
  }

  Future<AuctionPage> _fetchPage(Uri uri) async {
    final data = await _send('GET', uri, expectedStatus: 200);
    try {
      return AuctionPage.fromJson(data as Map<String, dynamic>);
    } on TypeError {
      throw const AuctionApiException('Format data lelang tidak sesuai.');
    } on FormatException {
      throw const AuctionApiException('Format data lelang tidak sesuai.');
    }
  }

  Uri _pageUri(Uri uri, int page) {
    if (page < 1) throw ArgumentError.value(page, 'page');
    return uri.replace(queryParameters: {'page': '$page'});
  }

  AuctionListing _parseAuction(dynamic data) {
    try {
      return AuctionListing.fromJson(data as Map<String, dynamic>);
    } on TypeError {
      throw const AuctionApiException('Format data lelang tidak sesuai.');
    } on FormatException {
      throw const AuctionApiException('Format data lelang tidak sesuai.');
    }
  }

  AuctionActionResult _parseAction(dynamic data) {
    try {
      return AuctionActionResult.fromJson(data as Map<String, dynamic>);
    } on TypeError {
      throw const AuctionApiException('Format respons lelang tidak sesuai.');
    } on FormatException {
      throw const AuctionApiException('Format respons lelang tidak sesuai.');
    }
  }

  Uri _detailUri(int id) {
    if (id < 1) throw ArgumentError.value(id, 'id');
    return endpoint.resolve('$id/');
  }

  Uri _actionUri(int? id, String action) {
    if (id == null) return endpoint.resolve(action);
    if (id < 1) throw ArgumentError.value(id, 'id');
    return endpoint.resolve('$id/$action');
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
        });
      if (body != null) request.body = jsonEncode(body);
      final streamed = await _client.send(request).timeout(timeout);
      final response = await http.Response.fromStream(streamed).timeout(timeout);
      if (response.statusCode != expectedStatus) throw _responseError(response);
      try {
        return jsonDecode(utf8.decode(response.bodyBytes));
      } on FormatException {
        throw const AuctionApiException('Server tidak mengirimkan data lelang yang valid.');
      }
    } on AuctionApiException {
      rethrow;
    } on TimeoutException {
      throw const AuctionApiException('Koneksi terlalu lama. Silakan coba lagi.');
    } on http.ClientException {
      throw const AuctionApiException('Tidak dapat terhubung. Periksa koneksi kamu.');
    }
  }

  AuctionApiException _responseError(http.Response response) {
    final status = response.statusCode;
    final fallback = switch (status) {
      401 || 403 => 'Sesi login tidak valid atau telah berakhir. Silakan masuk kembali.',
      404 => 'Lelang tidak ditemukan.',
      409 => 'Tawaran sedang diproses. Muat ulang halaman.',
      _ => 'Permintaan lelang gagal. Coba lagi.',
    };
    try {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is Map<String, dynamic>) {
        if (status == 401 || status == 403) {
          return AuctionApiException(fallback, statusCode: status);
        }
        final errors = <String, List<String>>{};
        for (final entry in data.entries) {
          if (entry.key == 'status') continue;
          final values = entry.value is List ? entry.value as List : [entry.value];
          errors[entry.key] = values.map((value) => value.toString()).toList();
        }
        final message = data['message']?.toString() ?? data['detail']?.toString();
        return AuctionApiException(message ?? _firstError(errors) ?? fallback, statusCode: status, fieldErrors: errors);
      }
    } on FormatException {
      // Redirects and HTML error pages are not valid API responses.
    }
    return AuctionApiException(fallback, statusCode: status);
  }

  String? _firstError(Map<String, List<String>> errors) {
    for (final values in errors.values) {
      if (values.isNotEmpty) return values.first;
    }
    return null;
  }
}
