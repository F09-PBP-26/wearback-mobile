import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wearback_mobile/features/account/services/auth_session.dart';
import 'package:wearback_mobile/features/listings/screens/catalog_screen.dart';
import 'package:wearback_mobile/features/listings/services/listing_service.dart';
import 'package:wearback_mobile/features/transactions/services/api_client_carts.dart';
import 'package:wearback_mobile/features/transactions/services/carts_service.dart';

Map<String, dynamic> listingJson(int id, String name, String? price) => {
  'id': id,
  'seller': 3,
  'seller_name': 'Seller',
  'name': name,
  'description': '',
  'price': price,
  'image_url': '',
  'category': 'outerwear',
  'size': 'M',
  'condition': 'good',
  'brand': '',
  'material': '',
  'style': '',
  'location': '',
  'stock': price == null ? 0 : 1,
  'is_available': price != null,
  'created_at': '2026-12-05T10:00:00Z',
  'updated_at': '2026-12-05T10:00:00Z',
};

CartController createTestCartController() {
  final cartApiClient = CartApiClient(
    client: MockClient((_) async => http.Response('[]', 200)),
    headersProvider: () async => <String, String>{},
  );

  return CartController(apiClient: cartApiClient);
}

AuthSessionController createTestAuthSession() {
  return AuthSessionController();
}

void main() {
  testWidgets('shows listings and loads the next API page', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final pagesRequested = <String>[];
    final client = ListingApiClient(
      listEndpoint: Uri.parse('https://example.test/api/v1/listings/'),
      client: MockClient((request) async {
        final page = request.url.queryParameters['page']!;
        pagesRequested.add(page);
        return http.Response(
          jsonEncode({
            'count': 2,
            'next': page == '1' ? 'https://example.test/api/v1/listings/?page=2' : null,
            'previous': page == '2' ? 'https://example.test/api/v1/listings/?page=1' : null,
            'results': page == '1'
                ? [listingJson(1, 'Jaket Denim', '150000.00')]
                : [listingJson(2, 'Mantel Lama', null)],
          }),
          200,
        );
      }),
    );

    final cartController = createTestCartController();
    final authSession = createTestAuthSession();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CatalogScreen(client: client, cartController: cartController, authSession: authSession),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Jaket Denim'), findsOneWidget);
    expect(find.text('Rp150.000'), findsOneWidget);
    expect(find.text('2 pakaian'), findsOneWidget);

    final next = find.byTooltip('Halaman berikutnya');
    await tester.ensureVisible(next);
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.text('Mantel Lama'), findsOneWidget);
    expect(find.text('Harga belum tersedia'), findsOneWidget);
    expect(find.text('Jaket Denim'), findsNothing);
    expect(pagesRequested, ['1', '2']);
  });

  testWidgets('shows an error and can retry to an empty catalog', (tester) async {
    var attempts = 0;
    final client = ListingApiClient(
      listEndpoint: Uri.parse('https://example.test/api/v1/listings/'),
      client: MockClient((_) async {
        attempts++;
        if (attempts == 1) return http.Response('{}', 503);
        return http.Response('{"count":0,"next":null,"previous":null,"results":[]}', 200);
      }),
    );

    final cartController = createTestCartController();
    final authSession = createTestAuthSession();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CatalogScreen(client: client, cartController: cartController, authSession: authSession),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Coba lagi'), findsOneWidget);

    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada pakaian yang ditampilkan.'), findsOneWidget);
    expect(attempts, 2);
  });

  testWidgets('tapping a listing card opens its detail page', (tester) async {
    final client = ListingApiClient(
      listEndpoint: Uri.parse('https://example.test/api/v1/listings/'),
      client: MockClient((request) async {
        if (request.url.path == '/api/v1/listings/1/') {
          return http.Response(
            jsonEncode({...listingJson(1, 'Jaket Denim', '150000.00'), 'description': 'Kondisi sangat baik.'}),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'count': 1,
            'next': null,
            'previous': null,
            'results': [listingJson(1, 'Jaket Denim', '150000.00')],
          }),
          200,
        );
      }),
    );

    final cartController = createTestCartController();
    final authSession = createTestAuthSession();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CatalogScreen(client: client, cartController: cartController, authSession: authSession),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Jaket Denim'));
    await tester.pumpAndSettle();

    expect(find.text('Kondisi sangat baik.'), findsOneWidget);
    expect(find.text('Spesifikasi produk'), findsOneWidget);
  });

  testWidgets('searches, filters, preserves filters on pagination, and resets', (tester) async {
    final requests = <Map<String, String>>[];
    final client = ListingApiClient(
      listEndpoint: Uri.parse('https://example.test/api/v1/listings/'),
      client: MockClient((request) async {
        final params = request.url.queryParameters;
        requests.add(params);
        final isEmptyResult = params['condition'] == 'fair';
        return http.Response(
          jsonEncode({
            'count': isEmptyResult ? 0 : 2,
            'next': !isEmptyResult && params['page'] == '1' ? 'https://example.test/api/v1/listings/?page=2' : null,
            'previous': params['page'] == '2' ? 'https://example.test/api/v1/listings/?page=1' : null,
            'results': isEmptyResult ? <Map<String, dynamic>>[] : [listingJson(1, 'Jaket Denim', '150000.00')],
          }),
          200,
        );
      }),
    );

    final cartController = createTestCartController();
    final authSession = createTestAuthSession();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CatalogScreen(client: client, cartController: cartController, authSession: authSession),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Jaket');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Outerwear'));
    await tester.pumpAndSettle();

    final next = find.byTooltip('Halaman berikutnya');
    await tester.ensureVisible(next);
    await tester.tap(next);
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButton<String?>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fair').last);
    await tester.pumpAndSettle();

    expect(find.text('Tidak ada pakaian yang sesuai dengan pencarian atau filter.'), findsOneWidget);

    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();

    expect(requests, [
      {'page': '1'},
      {'page': '1', 'search': 'Jaket'},
      {'page': '1', 'search': 'Jaket', 'category': 'outerwear'},
      {'page': '2', 'search': 'Jaket', 'category': 'outerwear'},
      {'page': '1', 'search': 'Jaket', 'category': 'outerwear', 'condition': 'fair'},
      {'page': '1'},
    ]);
  });

  testWidgets('shows Jual button only when signed in and reloads on create', (tester) async {
    var listFetches = 0;
    final client = ListingApiClient(
      listEndpoint: Uri.parse('https://example.test/api/v1/listings/'),
      client: MockClient((request) async {
        if (request.method == 'POST') {
          return http.Response(jsonEncode(listingJson(2, 'Blazer Baru', '200000.00')), 201);
        }
        listFetches++;
        return http.Response(
          jsonEncode({
            'count': listFetches,
            'next': null,
            'previous': null,
            'results': listFetches == 1
                ? [listingJson(1, 'Jaket Denim', '150000.00')]
                : [listingJson(2, 'Blazer Baru', '200000.00'), listingJson(1, 'Jaket Denim', '150000.00')],
          }),
          200,
        );
      }),
    );

    final cartController = createTestCartController();
    final authSession = createTestAuthSession();
    // Guest sees no Jual button.
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CatalogScreen(client: client, cartController: cartController, authSession: authSession),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Jual'), findsNothing);

    // Signed-in user sees Jual button and refreshes catalog after creating.
    listFetches = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CatalogScreen(
            key: const ValueKey('signed-in'),
            client: client,
            currentUserId: 3,
            cartController: cartController,
            authSession: authSession
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Jual'), findsOneWidget);

    await tester.tap(find.text('Jual'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextFormField, 'Nama pakaian *'), 'Blazer Baru');
    await tester.enterText(find.widgetWithText(TextFormField, 'Harga (Rp) *'), '200000');
    await tester.tap(find.text('Kategori *'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Outerwear').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Ukuran *'), 'M');
    await tester.tap(find.text('Kondisi *'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Good').last);
    await tester.pumpAndSettle();

    final submitBtn = find.text('Buat listing');
    await tester.scrollUntilVisible(submitBtn, 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(submitBtn);
    await tester.pumpAndSettle();

    expect(find.text('Blazer Baru'), findsOneWidget);
    expect(listFetches, 2);
  });

  testWidgets('renders brand header, search hint, and item card metadata badges', (tester) async {
    final client = ListingApiClient(
      listEndpoint: Uri.parse('https://example.test/api/v1/listings/'),
      client: MockClient((_) async {
        return http.Response(
          jsonEncode({
            'count': 2,
            'next': null,
            'previous': null,
            'results': [listingJson(1, 'Jaket Denim', '285000.00'), listingJson(2, 'Syal Rajut', null)],
          }),
          200,
        );
      }),
    );

    final cartController = createTestCartController();
    final authSession = createTestAuthSession();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CatalogScreen(client: client, cartController: cartController, authSession: authSession),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('WearBack'), findsOneWidget);
    expect(find.text('Cari di WearBack'), findsOneWidget);
    expect(find.text('OUTERWEAR'), findsNWidgets(2));
    expect(find.text('Size: M'), findsNWidgets(2));
    expect(find.text('Good'), findsNWidgets(2));
    expect(find.text('Tidak tersedia'), findsOneWidget);
  });
}
