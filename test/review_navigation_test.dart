import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wearback_mobile/features/reviews/screens/review_list_screen.dart';
import 'package:wearback_mobile/features/reviews/services/review_service.dart';

void main() {
  testWidgets('Pilih pesanan belum diulas, kirim, lalu daftar dimuat ulang', (tester) async {
    var created = false;
    final service = ReviewService(
      listEndpoint: Uri.parse('https://example.test/api/reviews/'),
      actionsEndpoint: Uri.parse('https://example.test/reviews/'),
      ordersEndpoint: Uri.parse('https://example.test/api/v1/transactions/history/'),
      get: (uri) async {
        if (uri.path.contains('transactions')) {
          return ReviewResponse(
            200,
            jsonEncode([
              {'id': 10, 'order_number': 'WB-10', 'item_name': 'Sudah diulas', 'status': 'completed'},
              {'id': 11, 'order_number': 'WB-11', 'item_name': 'Kemeja baru', 'status': 'completed'},
              {'id': 12, 'order_number': 'WB-12', 'item_name': 'Masih dikirim', 'status': 'delivered'},
            ]),
          );
        }
        return ReviewResponse(
          200,
          jsonEncode({
            'count': created ? 2 : 1,
            'next': null,
            'results': [
              {
                'id': 1,
                'transaction': 10,
                'product_name': 'Sudah diulas',
                'rating': 4,
                'comment': '',
                'tags': <String>[],
              },
              if (created)
                {
                  'id': 2,
                  'transaction': 11,
                  'product_name': 'Kemeja baru',
                  'rating': 5,
                  'comment': '',
                  'tags': <String>[],
                },
            ],
          }),
        );
      },
      post: (uri, fields) async {
        expect(uri.path, '/reviews/order/11/create/');
        expect(fields['rating'], ['5']);
        created = true;
        return const ReviewResponse(201, '{"message":"Review submitted.","html":"<div></div>"}');
      },
    );
    await tester.pumpWidget(MaterialApp(home: ReviewListScreen(service: service)));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Tulis Ulasan'));
    await tester.pumpAndSettle();
    expect(find.text('Sudah diulas'), findsNothing);
    expect(find.text('Masih dikirim'), findsNothing);
    expect(find.text('Kemeja baru'), findsOneWidget);
    await tester.tap(find.text('Beri Ulasan'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('5 bintang'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Kirim Ulasan'), 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kirim Ulasan'));
    await tester.pumpAndSettle();
    expect(created, isTrue);
    expect(find.text('Ulasan Saya'), findsOneWidget);
    expect(find.text('2 ulasan ditulis'), findsOneWidget);
  });

  testWidgets('Hapus perlu konfirmasi dan daftar diperbarui setelah sukses', (tester) async {
    var deletes = 0;
    final service = ReviewService(
      listEndpoint: Uri.parse('https://example.test/api/reviews/'),
      actionsEndpoint: Uri.parse('https://example.test/reviews/'),
      get: (_) async => ReviewResponse(
        200,
        jsonEncode({
          'count': deletes == 0 ? 1 : 0,
          'next': null,
          'results': [
            if (deletes == 0) {'id': 1, 'product_name': 'Jaket', 'rating': 5, 'comment': '', 'tags': <String>[]},
          ],
        }),
      ),
      post: (uri, _) async {
        expect(uri.path, '/reviews/1/delete/');
        deletes++;
        return const ReviewResponse(200, '{"message":"Deleted","html":"<div></div>"}');
      },
    );
    await tester.pumpWidget(MaterialApp(home: ReviewListScreen(service: service)));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Hapus'), 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(deletes, 0);
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus Ulasan'));
    await tester.pumpAndSettle();
    expect(deletes, 1);
    expect(find.text('Jaket'), findsNothing);
    expect(find.text('Belum ada ulasan'), findsOneWidget);
  });
}
