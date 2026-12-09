import 'dart:async';
import 'dart:convert';

import 'package:wearback_mobile/features/reviews/models/review.dart';
import 'package:wearback_mobile/features/reviews/models/review_draft.dart';
import 'package:wearback_mobile/features/reviews/models/review_order.dart';

// Modul autentikasi memasok fungsi GET yang membawa sesi pengguna bersama.
// Fungsi tersebut harus meminta JSON, bukan halaman HTML.
typedef ReviewGet = Future<ReviewResponse> Function(Uri uri);
typedef ReviewPost = Future<ReviewResponse> Function(Uri uri, Map<String, List<String>> fields);

class ReviewResponse {
  final int statusCode;
  final String body;
  const ReviewResponse(this.statusCode, this.body);
}

class ReviewFailure implements Exception {
  final String message;
  const ReviewFailure(this.message);
}

class ReviewService {
  final Uri listEndpoint;
  final ReviewGet get;
  final ReviewPost? post;
  final Uri? ordersEndpoint;
  final Uri? actionsEndpoint;
  final Duration timeout;

  const ReviewService({
    required this.listEndpoint,
    required this.get,
    this.post,
    this.ordersEndpoint,
    this.actionsEndpoint,
    this.timeout = const Duration(seconds: 15),
  });

  bool get canWrite => post != null && actionsEndpoint != null;
  bool get canChooseOrder => canWrite && ordersEndpoint != null;

  // API JSON belum mendukung filter. Baca seluruh halaman supaya ringkasan
  // dan hasil pencarian tidak hanya menghitung sepuluh ulasan pertama.
  Future<List<Review>> fetchAll() async {
    final reviews = <int, Review>{};
    for (var page = 1; ; page++) {
      final data = await fetchPage(page);
      final previousCount = reviews.length;
      for (final review in data.reviews) {
        reviews[review.id] = review;
      }
      if (!data.hasNext) return reviews.values.toList();
      if (reviews.length == previousCount || page >= 1000) {
        throw const ReviewFailure('Daftar ulasan belum dapat dimuat lengkap. Silakan coba lagi.');
      }
    }
  }

  Future<List<ReviewOrder>> fetchCompletedOrders() => _guard(() async {
    final endpoint = ordersEndpoint;
    if (endpoint == null) throw const ReviewFailure('Daftar pesanan belum tersedia.');
    final response = await get(endpoint).timeout(timeout);
    _checkStatus(response, 200);
    final data = jsonDecode(response.body) as List;
    return data
        .map((item) => ReviewOrder.fromJson(Map<String, dynamic>.from(item as Map)))
        .where((order) => order.status.toLowerCase() == 'completed' && order.hasLinkedListing)
        .toList();
  });

  Future<void> create(int transactionId, ReviewDraft draft) {
    if (transactionId < 1) throw ArgumentError.value(transactionId, 'transactionId');
    return _save('order/$transactionId/create/', draft, 201);
  }

  Future<void> update(int reviewId, ReviewDraft draft) {
    if (reviewId < 1) throw ArgumentError.value(reviewId, 'reviewId');
    return _save('$reviewId/edit/', draft, 200);
  }

  Future<void> delete(int reviewId) {
    if (reviewId < 1) throw ArgumentError.value(reviewId, 'reviewId');
    return _mutate('$reviewId/delete/', const {}, 200);
  }

  Future<void> _save(String path, ReviewDraft draft, int status) async {
    final error = draft.validationError;
    if (error != null) throw ReviewFailure(error);
    await _mutate(path, draft.toForm(), status);
  }

  // Endpoint CRUD website menerima form dengan tags berulang, bukan JSON.
  // Respons AJAX berisi HTML editor + message; HTML tidak dirender di mobile.
  Future<void> _mutate(String path, Map<String, List<String>> fields, int status) => _guard(() async {
    if (!canWrite) throw const ReviewFailure('Penyimpanan ulasan belum tersedia.');
    final response = await post!(actionsEndpoint!.resolve(path), fields).timeout(timeout);
    _checkStatus(response, status);
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (data['message'] is! String || (data['message'] as String).isEmpty || data['html'] is! String) {
      throw const FormatException('Respons penyimpanan tidak sesuai');
    }
  });

  void _checkStatus(ReviewResponse response, int expected) {
    if (response.statusCode == 401 ||
        response.statusCode == 403 ||
        (response.statusCode >= 300 && response.statusCode < 400)) {
      throw const ReviewFailure('Sesi tidak valid. Silakan masuk kembali.');
    }
    if (response.statusCode == 400 || response.statusCode == 409) {
      throw const ReviewFailure(
        'Ulasan ditolak. Pastikan pesanan selesai, memiliki produk terkait, bukan produk sendiri, '
        'dan belum pernah diulas. Muat ulang daftar sebelum mencoba lagi.',
      );
    }
    if (response.statusCode == 404) {
      throw const ReviewFailure('Ulasan atau pesanan tidak ditemukan, atau bukan milik kamu. Muat ulang daftar.');
    }
    if (response.statusCode != expected) {
      throw const ReviewFailure('Permintaan ulasan gagal. Silakan coba lagi.');
    }
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on ReviewFailure {
      rethrow;
    } on TimeoutException {
      throw const ReviewFailure('Koneksi terlalu lama. Muat ulang daftar untuk memeriksa hasil sebelum mencoba lagi.');
    } on FormatException {
      throw const ReviewFailure('Format data ulasan tidak sesuai. Silakan masuk kembali jika sesi berakhir.');
    } on TypeError {
      throw const ReviewFailure('Format data ulasan tidak sesuai.');
    } catch (_) {
      throw const ReviewFailure('Tidak dapat terhubung. Periksa koneksi kamu.');
    }
  }

  Future<ReviewPage> fetchPage(int page) async {
    if (page < 1) throw ArgumentError.value(page, 'page');
    final uri = listEndpoint.replace(queryParameters: {...listEndpoint.queryParameters, 'page': '$page'});
    try {
      final response = await get(uri).timeout(timeout);
      if (response.statusCode == 401 ||
          response.statusCode == 403 ||
          (response.statusCode >= 300 && response.statusCode < 400)) {
        throw const ReviewFailure('Silakan login untuk melihat ulasan kamu.');
      }
      if (response.statusCode != 200) {
        throw const ReviewFailure('Ulasan belum dapat dimuat. Coba lagi.');
      }
      return ReviewPage.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
    } on ReviewFailure {
      rethrow;
    } on TimeoutException {
      throw const ReviewFailure('Koneksi terlalu lama. Silakan coba lagi.');
    } on FormatException {
      throw const ReviewFailure('Format data ulasan tidak sesuai.');
    } on TypeError {
      throw const ReviewFailure('Format data ulasan tidak sesuai.');
    } catch (_) {
      throw const ReviewFailure('Tidak dapat terhubung. Periksa koneksi kamu.');
    }
  }
}
