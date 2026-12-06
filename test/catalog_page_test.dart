import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wearback_mobile/screens/listings/catalog_page.dart';
import 'package:wearback_mobile/services/listing_service.dart';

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
            'next': page == '1'
                ? 'https://example.test/api/v1/listings/?page=2'
                : null,
            'previous': page == '2'
                ? 'https://example.test/api/v1/listings/?page=1'
                : null,
            'results': page == '1'
                ? [listingJson(1, 'Jaket Denim', '150000.00')]
                : [listingJson(2, 'Mantel Lama', null)],
          }),
          200,
        );
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: CatalogPage(client: client)),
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

  testWidgets('shows an error and can retry to an empty catalog', (
    tester,
  ) async {
    var attempts = 0;
    final client = ListingApiClient(
      listEndpoint: Uri.parse('https://example.test/api/v1/listings/'),
      client: MockClient((_) async {
        attempts++;
        if (attempts == 1) return http.Response('{}', 503);
        return http.Response(
          '{"count":0,"next":null,"previous":null,"results":[]}',
          200,
        );
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: CatalogPage(client: client)),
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
            jsonEncode({
              ...listingJson(1, 'Jaket Denim', '150000.00'),
              'description': 'Kondisi sangat baik.',
            }),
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

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: CatalogPage(client: client)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Jaket Denim'));
    await tester.pumpAndSettle();

    expect(find.text('Kondisi sangat baik.'), findsOneWidget);
    expect(find.text('Spesifikasi produk'), findsOneWidget);
  });
}
