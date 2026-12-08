import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wearback_mobile/features/reviews/models/review.dart';
import 'package:wearback_mobile/features/reviews/screens/review_form_screen.dart';
import 'package:wearback_mobile/features/reviews/services/review_service.dart';

ReviewService serviceWithPost(ReviewPost post) => ReviewService(
  listEndpoint: Uri.parse('https://example.test/api/reviews/'),
  actionsEndpoint: Uri.parse('https://example.test/reviews/'),
  get: (_) async => const ReviewResponse(200, '{}'),
  post: post,
);

void main() {
  testWidgets('Rating wajib dan alasan rating rendah divalidasi sebelum mengirim', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: ReviewFormScreen(
          service: serviceWithPost((_, _) async {
            calls++;
            return const ReviewResponse(400, '{}');
          }),
          transactionId: 1,
          productName: 'Jaket',
        ),
      ),
    );
    await tester.scrollUntilVisible(find.text('Kirim Ulasan'), 250, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kirim Ulasan'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Pilih rating 1 sampai 5 bintang.'));
    expect(find.text('Pilih rating 1 sampai 5 bintang.'), findsOneWidget);
    await tester.scrollUntilVisible(find.byTooltip('2 bintang'), -250, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('2 bintang'));
    await tester.scrollUntilVisible(find.text('Kirim Ulasan'), 250, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kirim Ulasan'));
    await tester.pumpAndSettle();
    expect(find.text('Tuliskan alasan kamu memberikan rating 1 atau 2.'), findsOneWidget);
    expect(calls, 0);
  });

  testWidgets('Ubah terisi data lama, submit tunggal dan draft bertahan saat server gagal', (tester) async {
    final response = Completer<ReviewResponse>();
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: ReviewFormScreen(
          productName: 'Jaket',
          review: const Review(id: 7, productName: 'Jaket', rating: 4, comment: 'Nyaman', tags: ['Quality']),
          service: serviceWithPost((uri, fields) {
            calls++;
            expect(uri.path, '/reviews/7/edit/');
            expect(fields['comment'], ['Masih nyaman']);
            expect(fields['tags'], ['Quality']);
            return response.future;
          }),
        ),
      ),
    );
    expect(find.text('4 dari 5 bintang'), findsOneWidget);
    await tester.scrollUntilVisible(find.byType(TextField), 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Masih nyaman');
    await tester.scrollUntilVisible(find.text('Simpan Perubahan'), 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan Perubahan'));
    await tester.pump();
    expect(find.text('Menyimpan…'), findsOneWidget);
    await tester.tap(find.text('Menyimpan…'));
    expect(calls, 1);
    response.complete(const ReviewResponse(500, '<html>Error</html>'));
    await tester.pumpAndSettle();
    expect(find.text('Masih nyaman'), findsOneWidget);
    expect(find.text('Permintaan ulasan gagal. Silakan coba lagi.'), findsOneWidget);
  });

  testWidgets('Form tidak overflow pada layar 320px dan teks besar', (tester) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: ReviewFormScreen(
          service: serviceWithPost((_, _) async => const ReviewResponse(201, '{}')),
          transactionId: 1,
          productName: 'Jaket vintage dengan nama produk panjang untuk pengujian',
        ),
      ),
    );
    await tester.scrollUntilVisible(find.text('Kirim Ulasan'), 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
