import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wearback_mobile/features/transactions/models/cart.dart';
import 'package:wearback_mobile/features/transactions/models/format.dart';
import 'package:wearback_mobile/features/transactions/models/order.dart';
import 'package:wearback_mobile/features/transactions/screens/cart_screen.dart';
import 'package:wearback_mobile/features/transactions/screens/transaction_history_screen.dart';
import 'package:wearback_mobile/features/transactions/services/api_client_carts.dart';
import 'package:wearback_mobile/features/transactions/services/api_client_transactions.dart';
import 'package:wearback_mobile/features/transactions/services/carts_service.dart';

void main() {
  group('Formatters & models', () {
    test('formatRupiah formats positive, zero, and negative values', () {
      expect(formatRupiah(0), 'Rp 0');
      expect(formatRupiah(150000), 'Rp 150.000');
      expect(formatRupiah(-1000), '-Rp 1.000');
    });

    test('formatDateLong uses Bahasa Indonesia month names', () {
      expect(formatDateLong(DateTime(2026, 5, 14)), '14 Mei 2026');
      expect(formatDateLong(DateTime(2026, 12, 1)), '1 Desember 2026');
    });

    test('Order.fromJson parses fields and exposes Indonesian labels', () {
      final order = Order.fromJson({
        'id': 7,
        'order_number': 'WB-2026-007',
        'created_at': '2026-05-14T10:00:00Z',
        'status': 'cancelled',
        'item_name': 'Jaket Denim',
        'item_count': 3,
        'seller_name': 'Alya',
        'price': '125000.00',
        'status_message': 'Payment time expired',
      });

      expect(order.displayNumber, 'WB-2026-007');
      expect(order.displayTitle, 'Jaket Denim + 2 produk lainnya');
      expect(order.price, 125000);
      expect(order.paymentExpired, isTrue);
    });

    test('CartItem.fromJson parses string prices and defaults', () {
      final item = CartItem.fromJson({
        'id': 1,
        'listing_id': 9,
        'listing_name': 'Kemeja Linen',
        'listing_price': '85000.00',
        'listing_stock': 3,
        'quantity': 2,
        'selected': true,
      });

      expect(item.price, 85000);
      expect(item.total, 170000);
      expect(item.sizeLabel, 'Tidak disebutkan');
      expect(item.conditionLabel, 'Tidak disebutkan');
      expect(item.canIncrease, isTrue);
      expect(item.canDecrease, isTrue);
    });
  });

  group('TransactionService', () {
    test('returns parsed orders on 200 JSON list', () async {
      final service = TransactionService(
        endpoint: Uri.parse('https://example.test/api/v1/transactions/history/'),
        headersProvider: () => {'Cookie': 'sessionid=abc'},
        client: MockClient((request) async {
          expect(request.headers['Cookie'], 'sessionid=abc');
          return http.Response(
            jsonEncode([
              {
                'id': 1,
                'order_number': 'WB-001',
                'created_at': '2026-05-10T08:00:00Z',
                'status': 'completed',
                'item_name': 'Sweater Rajut',
                'item_count': 1,
                'price': 90000,
              },
            ]),
            200,
          );
        }),
      );
      addTearDown(service.close);

      final orders = await service.getTransactionHistory();
      expect(orders, hasLength(1));
      expect(orders.first.itemName, 'Sweater Rajut');
    });

    test('handles 401, HTML 500, and timeout cleanly', () async {
      final authService = TransactionService(
        endpoint: Uri.parse('https://example.test/api/v1/transactions/history/'),
        client: MockClient((_) async => http.Response('<html>Login</html>', 302)),
      );
      addTearDown(authService.close);
      await expectLater(
        authService.getTransactionHistory(),
        throwsA(isA<TransactionApiException>().having((e) => e.isAuthError, 'isAuthError', isTrue)),
      );

      final htmlService = TransactionService(
        endpoint: Uri.parse('https://example.test/api/v1/transactions/history/'),
        client: MockClient((_) async => http.Response('<html>Server Error</html>', 500)),
      );
      addTearDown(htmlService.close);
      await expectLater(
        htmlService.getTransactionHistory(),
        throwsA(isA<TransactionApiException>().having((e) => e.message.contains('<html>'), 'no raw html', isFalse)),
      );

      final timeoutService = TransactionService(
        endpoint: Uri.parse('https://example.test/api/v1/transactions/history/'),
        timeout: const Duration(milliseconds: 10),
        client: MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          return http.Response('[]', 200);
        }),
      );
      addTearDown(timeoutService.close);
      await expectLater(timeoutService.getTransactionHistory(), throwsA(isA<TransactionApiException>()));
    });
  });

  group('CartController & CartApiClient', () {
    test('loads cart, toggles selection, and validates checkout', () async {
      final api = CartApiClient(
        endpoint: Uri.parse('https://example.test/api/v1/cart/'),
        client: MockClient((request) async {
          if (request.method == 'GET') {
            return http.Response(
              jsonEncode([
                {
                  'id': 10,
                  'listing_id': 2,
                  'listing_name': 'Kaos Vintage',
                  'listing_price': '50000',
                  'listing_stock': 5,
                  'quantity': 1,
                  'selected': false,
                },
              ]),
              200,
            );
          }
          if (request.method == 'PATCH') {
            return http.Response(
              jsonEncode({
                'id': 10,
                'listing_id': 2,
                'listing_name': 'Kaos Vintage',
                'listing_price': '50000',
                'listing_stock': 5,
                'quantity': 1,
                'selected': true,
              }),
              200,
            );
          }
          return http.Response('{}', 200);
        }),
      );
      final controller = CartController(apiClient: api);
      addTearDown(() {
        api.close();
        controller.dispose();
      });

      await controller.load();
      expect(controller.productCount, 1);
      expect(controller.hasSelection, isFalse);

      await expectLater(controller.checkout(), throwsA(isA<TransactionApiException>()));

      await controller.toggleSelected(10);
      expect(controller.hasSelection, isTrue);
      expect(controller.total, 50000);
    });

    test('addToCart sends Cookie, X-CSRFToken, and Referer headers on POST', () async {
      late http.Request capturedRequest;
      final api = CartApiClient(
        endpoint: Uri.parse('https://example.test/api/v1/cart/'),
        headersProvider: () => {'Cookie': 'sessionid=sess123; csrftoken=csrf456', 'X-CSRFToken': 'csrf456'},
        client: MockClient((request) async {
          capturedRequest = request;
          return http.Response(
            jsonEncode({
              'id': 11,
              'listing_id': 42,
              'listing_name': 'Jaket Denim',
              'listing_price': '120000',
              'listing_stock': 3,
              'quantity': 1,
              'selected': true,
            }),
            201,
          );
        }),
      );
      addTearDown(api.close);

      final item = await api.addToCart(listingId: 42, quantity: 1);
      expect(item.listingId, 42);
      expect(capturedRequest.method, 'POST');
      expect(capturedRequest.url.toString(), 'https://example.test/api/v1/cart/add/42/');
      expect(capturedRequest.headers['Cookie'], 'sessionid=sess123; csrftoken=csrf456');
      expect(capturedRequest.headers['X-CSRFToken'], 'csrf456');
      expect(capturedRequest.headers['Referer'], 'https://example.test/api/v1/cart/add/42/');
    });
  });

  group('Screens', () {
    testWidgets('TransactionHistoryScreen shows guest prompt when unauthenticated', (tester) async {
      var authTapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: TransactionHistoryScreen(
            authenticated: false,
            onAuthenticate: () async {
              authTapped = true;
              return false;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Masuk untuk melihat riwayat transaksi kamu.'), findsOneWidget);
      await tester.tap(find.text('Masuk'));
      await tester.pumpAndSettle();
      expect(authTapped, isTrue);
    });

    testWidgets('TransactionHistoryScreen filters and searches case-insensitively', (tester) async {
      final orders = [
        Order(
          pk: 1,
          orderNumber: 'WB-101',
          createdAt: DateTime(2026, 5, 1),
          status: OrderStatus.completed,
          itemName: 'Jaket Corduroy',
          itemCount: 1,
          sellerName: 'Budi',
          price: 120000,
        ),
        Order(
          pk: 2,
          orderNumber: 'WB-202',
          createdAt: DateTime(2026, 5, 2),
          status: OrderStatus.cancelled,
          itemName: 'Celana Chino',
          itemCount: 1,
          sellerName: 'Siti',
          price: 80000,
        ),
      ];

      await tester.pumpWidget(MaterialApp(home: TransactionHistoryScreen(orders: orders)));
      await tester.pumpAndSettle();

      expect(find.text('Jaket Corduroy'), findsOneWidget);
      expect(find.text('Celana Chino'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'wb-101');
      await tester.pumpAndSettle();

      expect(find.text('Jaket Corduroy'), findsOneWidget);
      expect(find.text('Celana Chino'), findsNothing);
    });

    testWidgets('CartScreen renders empty state and items cleanly', (tester) async {
      final api = CartApiClient(
        endpoint: Uri.parse('https://example.test/api/v1/cart/'),
        client: MockClient((_) async => http.Response('[]', 200)),
      );
      addTearDown(api.close);

      await tester.pumpWidget(MaterialApp(home: CartScreen(apiClient: api)));
      await tester.pumpAndSettle();

      expect(find.text('Keranjang kamu masih kosong'), findsOneWidget);
    });
  });
}
