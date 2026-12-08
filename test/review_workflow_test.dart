import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:wearback_mobile/features/reviews/models/review.dart';
import 'package:wearback_mobile/features/reviews/models/review_draft.dart';
import 'package:wearback_mobile/features/reviews/models/review_filter.dart';
import 'package:wearback_mobile/features/reviews/services/review_service.dart';

void main() {
  test('Validasi mengikuti aturan website termasuk alasan rating rendah', () {
    expect(const ReviewDraft(rating: 0, comment: '').validationError, isNotNull);
    expect(const ReviewDraft(rating: 6, comment: '').validationError, isNotNull);
    expect(const ReviewDraft(rating: 2, comment: '  ').validationError, contains('alasan'));
    expect(const ReviewDraft(rating: 1, comment: 'Barang rusak').validationError, isNull);
    expect(const ReviewDraft(rating: 5, comment: '').validationError, isNull);
    expect(ReviewDraft(rating: 5, comment: 'a' * 501).validationError, isNotNull);
    expect(const ReviewDraft(rating: 5, comment: '', tags: ['Palsu']).validationError, isNotNull);
    expect(const ReviewDraft(rating: 5, comment: '', tags: ['Quality', 'Quality']).validationError, isNotNull);
  });

  test('CRUD memakai endpoint website, form berulang, tanpa ID pemilik/produk dalam payload', () async {
    final calls = <String>[];
    final service = ReviewService(
      listEndpoint: Uri.parse('https://example.test/api/reviews/'),
      actionsEndpoint: Uri.parse('https://example.test/reviews/'),
      get: (_) async => const ReviewResponse(200, '{}'),
      post: (uri, fields) async {
        calls.add(uri.path);
        if (!uri.path.endsWith('delete/')) {
          expect(fields, {
            'rating': ['4'],
            'comment': ['Bagus & rapi'],
            'tags': ['Quality', 'Packaging'],
          });
        } else {
          expect(fields, isEmpty);
        }
        return ReviewResponse(
          uri.path.endsWith('create/') ? 201 : 200,
          '{"html":"<div>editor</div>","message":"Saved"}',
        );
      },
    );
    const draft = ReviewDraft(rating: 4, comment: ' Bagus & rapi ', tags: ['Quality', 'Packaging']);
    await service.create(12, draft);
    await service.update(7, draft);
    await service.delete(7);
    expect(calls, ['/reviews/order/12/create/', '/reviews/7/edit/', '/reviews/7/delete/']);
  });

  test('Membaca seluruh halaman sebelum mencari dan menghitung ringkasan', () async {
    final service = ReviewService(
      listEndpoint: Uri.parse('https://example.test/api/reviews/'),
      get: (uri) async {
        final page = int.parse(uri.queryParameters['page']!);
        return ReviewResponse(
          200,
          jsonEncode({
            'count': 2,
            'next': page == 1 ? 'https://example.test/api/reviews/?page=2' : null,
            'results': [
              {
                'id': page,
                'transaction': page + 10,
                'listing': page + 20,
                'product_name': page == 1 ? 'Jaket' : 'Kemeja',
                'rating': page == 1 ? 3 : 5,
                'comment': page == 1 ? '' : 'Sangat rapi',
                'tags': <String>[],
                'created_at': '2026-10-0${page}T12:00:00Z',
                'updated_at': '2026-10-03T12:00:00Z',
              },
            ],
          }),
        );
      },
    );
    final all = await service.fetchAll();
    expect(all.length, 2);
    expect(all.last.transactionId, 12);
    expect(filterReviews(all, query: 'RAPI', rating: 5).single.productName, 'Kemeja');
    expect(filterReviews(all, sort: ReviewSort.highest).first.id, 2);
    expect(filterReviews(all, sort: ReviewSort.oldest).first.id, 1);
    expect(filterReviews(all, query: 'tidak ada'), isEmpty);
  });

  test('Pagination yang tidak maju gagal, bukan mengulang tanpa batas', () async {
    final service = ReviewService(
      listEndpoint: Uri.parse('https://example.test/api/reviews/'),
      get: (_) async => const ReviewResponse(200, '{"count":1,"next":"?page=2","results":[]}'),
    );
    await expectLater(service.fetchAll(), throwsA(isA<ReviewFailure>()));
  });

  test('Pemilih pesanan hanya mengambil status completed', () async {
    final service = ReviewService(
      listEndpoint: Uri.parse('https://example.test/api/reviews/'),
      ordersEndpoint: Uri.parse('https://example.test/api/v1/transactions/history/'),
      get: (uri) async {
        expect(uri.path, '/api/v1/transactions/history/');
        return ReviewResponse(
          200,
          jsonEncode([
            for (final status in ['completed', 'delivered', 'ongoing', 'cancelled'])
              {'id': 1, 'order_number': 'WB-01', 'item_name': 'Jaket', 'seller_name': 'Toko', 'status': status},
          ]),
        );
      },
    );
    expect((await service.fetchCompletedOrders()).single.status, 'completed');
  });

  for (final status in [302, 400, 401, 403, 404, 409, 500]) {
    test('CRUD menolak HTTP $status dan tidak menganggapnya sukses', () async {
      final service = ReviewService(
        listEndpoint: Uri.parse('https://example.test/api/reviews/'),
        actionsEndpoint: Uri.parse('https://example.test/reviews/'),
        get: (_) async => const ReviewResponse(200, '{}'),
        post: (_, _) async => ReviewResponse(status, '<html>Error</html>'),
      );
      await expectLater(service.delete(1), throwsA(isA<ReviewFailure>()));
    });
  }

  test('Respons HTML sukses dan JSON tidak lengkap tidak dianggap tersimpan', () async {
    for (final body in ['<html>Login</html>', '{}']) {
      final service = ReviewService(
        listEndpoint: Uri.parse('https://example.test/api/reviews/'),
        actionsEndpoint: Uri.parse('https://example.test/reviews/'),
        get: (_) async => const ReviewResponse(200, '{}'),
        post: (_, _) async => ReviewResponse(200, body),
      );
      await expectLater(service.delete(1), throwsA(isA<ReviewFailure>()));
    }
  });

  test('Timeout penyimpanan meminta pengguna memeriksa hasil sebelum mengulang', () async {
    final service = ReviewService(
      listEndpoint: Uri.parse('https://example.test/api/reviews/'),
      actionsEndpoint: Uri.parse('https://example.test/reviews/'),
      timeout: const Duration(milliseconds: 1),
      get: (_) async => const ReviewResponse(200, '{}'),
      post: (_, _) => Completer<ReviewResponse>().future,
    );
    await expectLater(
      service.delete(1),
      throwsA(isA<ReviewFailure>().having((e) => e.message, 'pesan', contains('memeriksa hasil'))),
    );
  });

  test('Rating dari server di luar rentang ditolak', () {
    expect(
      () => Review.fromJson({'id': 1, 'product_name': 'Jaket', 'rating': 9, 'comment': '', 'tags': <String>[]}),
      throwsFormatException,
    );
  });
}
