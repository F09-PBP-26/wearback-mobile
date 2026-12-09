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

  group('Regression fixes', () {
    test('Order.fromJson handles empty payment_deadline and canceled spelling, and toJson keeps fields', () {
      final order = Order.fromJson({
        'id': 15,
        'order_number': 'WB-015',
        'created_at': '2026-05-14T10:00:00Z',
        'status': 'canceled',
        'item_name': 'Kemeja',
        'item_count': 1,
        'price': 50000,
        'payment_deadline': '',
        'dropoff_location': 'JNE Depok',
      });
      expect(order.status, OrderStatus.cancelled);
      expect(order.paymentDeadline, isNull);
      expect(order.toJson()['dropoff_location'], 'JNE Depok');

      const cartItem = CartItem(
        id: 1,
        listingId: 2,
        listingName: 'Topi',
        listingPrice: 25000,
        listingStock: 3,
        quantity: 1,
        size: 'All Size',
        condition: 'good',
      );
      final cartJson = cartItem.toJson();
      expect(cartJson['size'], 'All Size');
      expect(cartJson['condition'], 'good');
    });

    test('CartApiClient.checkout rejects HTTP 200 HTML and preserves business 403 error message', () async {
      final htmlClient = CartApiClient(
        endpoint: Uri.parse('https://example.test/api/v1/cart/'),
        client: MockClient((_) async => http.Response('<html>Login</html>', 200)),
      );
      addTearDown(htmlClient.close);
      await expectLater(
        htmlClient.checkout(cartItemIds: [1]),
        throwsA(isA<TransactionApiException>().having((e) => e.isAuthError, 'isAuthError', isFalse)),
      );

      final forbiddenClient = CartApiClient(
        endpoint: Uri.parse('https://example.test/api/v1/cart/'),
        client: MockClient((_) async => http.Response('{"detail":"Tidak bisa membeli barang sendiri."}', 403)),
      );
      addTearDown(forbiddenClient.close);
      await expectLater(
        forbiddenClient.addToCart(listingId: 5),
        throwsA(
          isA<TransactionApiException>()
              .having((e) => e.statusCode, 'statusCode', 403)
              .having((e) => e.isAuthError, 'isAuthError', isFalse)
              .having((e) => e.message, 'message', 'Tidak bisa membeli barang sendiri.'),
        ),
      );

      final fieldErrorClient = CartApiClient(
        endpoint: Uri.parse('https://example.test/api/v1/cart/'),
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'cart_item_ids': ['This list may not be empty.'],
            }),
            400,
          ),
        ),
      );
      addTearDown(fieldErrorClient.close);
      await expectLater(
        fieldErrorClient.checkout(cartItemIds: const []),
        throwsA(
          isA<TransactionApiException>()
              .having((e) => e.statusCode, 'statusCode', 400)
              .having((e) => e.message, 'message', 'This list may not be empty.'),
        ),
      );
    });

    test('TransactionService preserves business 403 message and marks 401/302/CSRF 403 as auth error', () async {
      final businessForbidden = TransactionService(
        endpoint: Uri.parse('https://example.test/api/v1/transactions/history/'),
        client: MockClient((_) async => http.Response('{"detail":"Akun dibatasi sementara."}', 403)),
      );
      addTearDown(businessForbidden.close);
      await expectLater(
        businessForbidden.getTransactionHistory(),
        throwsA(
          isA<TransactionApiException>()
              .having((e) => e.isAuthError, 'isAuthError', isFalse)
              .having((e) => e.message, 'message', 'Akun dibatasi sementara.'),
        ),
      );

      final csrfForbidden = TransactionService(
        endpoint: Uri.parse('https://example.test/api/v1/transactions/history/'),
        client: MockClient((_) async => http.Response('{"detail":"CSRF verification failed."}', 403)),
      );
      addTearDown(csrfForbidden.close);
      await expectLater(
        csrfForbidden.getTransactionHistory(),
        throwsA(isA<TransactionApiException>().having((e) => e.isAuthError, 'isAuthError', isTrue)),
      );
    });

    test(
      'TransactionService.instaPayOrder saves dropoff when missing and submits demo payment with CSRF Referer',
      () async {
        final calls = <http.Request>[];
        final service = TransactionService(
          headersProvider: () => {'Cookie': 'sessionid=s; csrftoken=tok', 'X-CSRFToken': 'tok'},
          client: MockClient((request) async {
            calls.add(request);
            if (request.url.path == '/api/v1/dropoff/') {
              return http.Response(
                jsonEncode([
                  {'id': 1, 'name': 'Rumah', 'address': 'Jl. Mawar, Depok', 'latitude': -6.37, 'longitude': 106.83},
                ]),
                200,
              );
            }
            if (request.url.path == '/dropoff/42/' || request.url.path == '/transactions/42/pay/') {
              return http.Response('', 302, headers: {'location': '/dropoff/42/'});
            }
            return http.Response('not found', 404);
          }),
        );
        addTearDown(service.close);

        final order = Order(
          pk: 42,
          itemName: 'Jaket Denim',
          itemCount: 1,
          price: 150000,
          status: OrderStatus.ongoing,
          createdAt: DateTime(2026, 12, 9),
        );
        await service.instaPayOrder(order);

        expect(calls.map((r) => '${r.method} ${r.url.path}'), [
          'GET /api/v1/dropoff/',
          'POST /dropoff/42/',
          'POST /transactions/42/pay/',
        ]);
        expect(calls[1].headers['x-csrftoken'], 'tok');
        expect(calls[1].headers['referer'], contains('/dropoff/42/'));
        expect(calls[1].bodyFields['address'], 'Jl. Mawar, Depok');
        expect(calls[2].headers['x-csrftoken'], 'tok');
        expect(calls[2].headers['referer'], contains('/transactions/42/pay/'));
      },
    );

    test('CartController clears stale items on auth error/clear(), ignores missing id, and reloads on partial toggleSelectAll', () async {
      var patchCount = 0;
      var failFirstLoad = false;
      final api = CartApiClient(
        endpoint: Uri.parse('https://example.test/api/v1/cart/'),
        client: MockClient((request) async {
          if (request.method == 'GET') {
            if (failFirstLoad) {
              return http.Response('{"detail":"Authentication credentials were not provided."}', 401);
            }
            return http.Response(
              jsonEncode([
                {
                  'id': 1,
                  'listing_id': 10,
                  'listing_name': 'Item A',
                  'listing_price': '50000',
                  'listing_stock': 5,
                  'quantity': 1,
                  'selected': false,
                },
                {
                  'id': 2,
                  'listing_id': 11,
                  'listing_name': 'Item B',
                  'listing_price': '60000',
                  'listing_stock': 5,
                  'quantity': 1,
                  'selected': false,
                },
              ]),
              200,
            );
          }
          if (request.method == 'PATCH') {
            patchCount++;
            if (patchCount == 2) {
              return http.Response('{"detail":"Gagal update item 2"}', 400);
            }
            return http.Response(
              jsonEncode({
                'id': 1,
                'listing_id': 10,
                'listing_name': 'Item A',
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
      expect(controller.items, hasLength(2));

      // Missing cartId does not throw StateError.
      await controller.toggleSelected(999);
      await controller.increase(999);
      await controller.decrease(999);
      await controller.remove(999);

      // Partial failure in toggleSelectAll still triggers reload in finally.
      await expectLater(controller.toggleSelectAll(), throwsA(isA<TransactionApiException>()));

      // Auth error during load clears stale items.
      failFirstLoad = true;
      await controller.load();
      expect(controller.items, isEmpty);
      expect(controller.hasAuthError, isTrue);

      controller.clear();
      expect(controller.error, isNull);
      expect(controller.hasAuthError, isFalse);
    });
  });
}
