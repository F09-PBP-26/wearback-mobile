import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wearback_mobile/features/account/services/auth_session.dart';
import 'package:wearback_mobile/features/listings/screens/listing_detail_screen.dart';
import 'package:wearback_mobile/features/listings/services/listing_service.dart';
import 'package:wearback_mobile/features/transactions/services/api_client_carts.dart';
import 'package:wearback_mobile/features/transactions/services/carts_service.dart';

Map<String, dynamic> detailJson({
  int id = 1,
  String name = 'Jaket Denim',
  String description = 'Masih mulus, jarang dipakai.',
  String? price = '150000.00',
  String brand = 'UNIQLO',
  String material = 'Katun',
  String style = 'Kasual',
  String size = 'L',
  String location = 'Depok',
  int stock = 2,
  bool isAvailable = true,
  String? contactEmail,
  bool includeContactEmail = false,
}) => {
  'id': id,
  'seller': 3,
  'seller_name': 'Alya',
  'name': name,
  'description': description,
  'price': price,
  'image_url': '',
  'category': 'outerwear',
  'size': size,
  'condition': 'like_new',
  'brand': brand,
  'material': material,
  'style': style,
  'location': location,
  'stock': stock,
  'is_available': isAvailable,
  if (includeContactEmail) 'contact_email': contactEmail,
  'created_at': '2026-12-05T10:00:00Z',
  'updated_at': '2026-12-05T10:00:00Z',
};

CartController createTestCartController() {
  final cartApiClient = CartApiClient(
    client: MockClient((request) async {
      if (request.method == 'POST') {
        return http.Response(
          jsonEncode({
            'id': 1,
            'listing_id': 2,
            'listing_name': 'Jaket Denim',
            'listing_price': 150000,
            'listing_stock': 2,
            'quantity': 2,
            'selected': false,
          }),
          201,
        );
      }

      if (request.method == 'GET') {
        return http.Response('[]', 200);
      }

      return http.Response('{}', 404);
    }),
    headersProvider: () => <String, String>{},
  );

  return CartController(apiClient: cartApiClient);
}

AuthSessionController createTestAuthSession() {
  return AuthSessionController();
}

void main() {
  testWidgets('shows full listing detail and guest contact prompt', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    Uri? requestedUri;
    final client = ListingApiClient(
      listEndpoint: Uri.parse('https://example.test/api/v1/listings/'),
      client: MockClient((request) async {
        requestedUri = request.url;
        return http.Response(jsonEncode(detailJson(id: 7)), 200);
      }),
    );

    final cartController = createTestCartController();
    final authSession = createTestAuthSession();
    await tester.pumpWidget(
      MaterialApp(
        home: ListingDetailScreen(listingId: 7, client: client, cartController: cartController, authSession: authSession),
      ),
    );
    await tester.pumpAndSettle();

    expect(requestedUri, Uri.parse('https://example.test/api/v1/listings/7/'));
    expect(find.text('Jelajahi item'), findsOneWidget);
    expect(find.text('Cart'), findsOneWidget);
    expect(find.text('Jaket Denim'), findsOneWidget);
    expect(find.text('Add to cart'), findsOneWidget);
    expect(find.text('Rp150.000'), findsOneWidget);
    expect(find.text('Tersedia · 2 stok'), findsOneWidget);
    expect(find.text('Masih mulus, jarang dipakai.'), findsOneWidget);
    expect(find.text('Outerwear'), findsOneWidget);
    expect(find.text('UNIQLO'), findsOneWidget);
    expect(find.text('Like New'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(find.text('Alya'), findsOneWidget);
    expect(find.text('Depok'), findsOneWidget);
    expect(find.text('Login untuk melihat kontak penjual.'), findsOneWidget);
  });

  testWidgets('handles fallback fields, sold-out state, and seller email', (tester) async {
    final client = ListingApiClient(
      listEndpoint: Uri.parse('https://example.test/api/v1/listings/'),
      client: MockClient(
        (_) async => http.Response(
          jsonEncode(
            detailJson(
              description: '',
              price: null,
              brand: '',
              material: '',
              style: '',
              size: '',
              location: '',
              stock: 0,
              isAvailable: false,
              includeContactEmail: true,
              contactEmail: 'alya@example.com',
            ),
          ),
          200,
        ),
      ),
    );

    final cartController = createTestCartController();
    final authSession = createTestAuthSession();
    await tester.pumpWidget(
      MaterialApp(
        home: ListingDetailScreen(listingId: 1, client: client, cartController: cartController, authSession: authSession),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Harga belum tersedia'), findsOneWidget);
    expect(find.text('Stok habis'), findsNWidgets(2));
    expect(find.text('Penjual belum menambahkan deskripsi.'), findsOneWidget);
    expect(find.text('Tidak dicantumkan'), findsNWidgets(4));

    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(find.text('Lokasi belum dicantumkan'), findsOneWidget);
    expect(find.text('alya@example.com'), findsOneWidget);
  });

  testWidgets('shows error and retries successfully', (tester) async {
    var attempts = 0;
    final client = ListingApiClient(
      listEndpoint: Uri.parse('https://example.test/api/v1/listings/'),
      client: MockClient((_) async {
        attempts++;
        if (attempts == 1) return http.Response('{}', 404);
        return http.Response(jsonEncode(detailJson(id: 9)), 200);
      }),
    );

    final cartController = createTestCartController();
    final authSession = createTestAuthSession();
    await tester.pumpWidget(
      MaterialApp(
        home: ListingDetailScreen(listingId: 9, client: client, cartController: cartController, authSession: authSession),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Coba lagi'), findsOneWidget);

    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Rp150.000'), findsOneWidget);
    expect(attempts, 2);
  });

  testWidgets('hides owner actions for guests and non-owners', (tester) async {
    final client = ListingApiClient(
      listEndpoint: Uri.parse('https://example.test/api/v1/listings/'),
      client: MockClient((_) async => http.Response(jsonEncode(detailJson(id: 5)), 200)),
    );

    final cartController = createTestCartController();
    final authSession = createTestAuthSession();
    await tester.pumpWidget(
      MaterialApp(
        home: ListingDetailScreen(listingId: 5, client: client, currentUserId: 9, cartController: cartController, authSession: authSession),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Edit listing'), findsNothing);
    expect(find.byTooltip('Hapus listing'), findsNothing);
  });

  testWidgets('shows 409 error snackbar on blocked delete, then deletes', (tester) async {
    var deleteAttempts = 0;
    var changedCount = 0;

    final client = ListingApiClient(
      listEndpoint: Uri.parse('https://example.test/api/v1/listings/'),
      client: MockClient((request) async {
        if (request.method == 'GET') {
          return http.Response(jsonEncode(detailJson(id: 5)), 200);
        }
        deleteAttempts++;
        if (deleteAttempts == 1) {
          return http.Response(jsonEncode({'detail': 'This listing has buyer reviews and cannot be deleted.'}), 409);
        }
        return http.Response('', 204);
      }),
    );

    final cartController = createTestCartController();
    final authSession = createTestAuthSession();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => ListingDetailScreen(
                      listingId: 5,
                      client: client,
                      currentUserId: 3,
                      cartController: cartController,
                      authSession: authSession,
                      onChanged: () => changedCount++,
                    ),
                  ),
                );
              },
              child: const Text('Open detail'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open detail'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Edit listing'), findsOneWidget);
    expect(find.byTooltip('Hapus listing'), findsOneWidget);

    // First delete hits 409 -> stays on page and shows SnackBar.
    await tester.tap(find.byTooltip('Hapus listing'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();

    expect(find.text('This listing has buyer reviews and cannot be deleted.'), findsOneWidget);
    expect(find.byTooltip('Hapus listing'), findsOneWidget);
    expect(changedCount, 0);

    // Second delete succeeds -> pops back and notifies onChanged.
    await tester.tap(find.byTooltip('Hapus listing'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();

    expect(find.text('Open detail'), findsOneWidget);
    expect(changedCount, 1);
  });

  testWidgets('updates quantity within stock bounds and adds to cart', (tester) async {
    final client = ListingApiClient(
      listEndpoint: Uri.parse('https://example.test/api/v1/listings/'),
      client: MockClient((_) async => http.Response(jsonEncode(detailJson(id: 2, stock: 2)), 200)),
    );

    final cartController = createTestCartController();
    final authSession = createTestAuthSession();
    await tester.pumpWidget(
      MaterialApp(
        home: ListingDetailScreen(listingId: 2, client: client, cartController: cartController, authSession: authSession),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1'), findsOneWidget);

    await tester.tap(find.text('+'));
    await tester.pump();
    expect(find.text('2'), findsOneWidget);

    // Clamped at stock (2).
    await tester.tap(find.text('+'));
    await tester.pump();
    expect(find.text('2'), findsOneWidget);

    await tester.tap(find.text('Add to cart'));
    await tester.pump();
    expect(find.text('2 × Jaket Denim ditambahkan ke keranjang.'), findsOneWidget);
  });
}
