import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wearback_mobile/features/listings/models/listing.dart';
import 'package:wearback_mobile/features/listings/screens/listing_form_screen.dart';
import 'package:wearback_mobile/features/listings/services/listing_service.dart';

Map<String, dynamic> savedListingJson({
  int id = 10,
  String name = 'Kemeja Linen',
  String price = '120000.00',
  String category = 'tops',
  String size = 'M',
  String condition = 'great',
  int stock = 1,
}) => {
  'id': id,
  'seller': 3,
  'seller_name': 'Alya',
  'name': name,
  'description': '',
  'price': price,
  'image_url': '',
  'category': category,
  'size': size,
  'condition': condition,
  'brand': '',
  'material': '',
  'style': '',
  'location': '',
  'stock': stock,
  'is_available': stock > 0,
  'contact_email': '',
  'created_at': '2026-12-06T10:00:00Z',
  'updated_at': '2026-12-06T10:00:00Z',
};

void main() {
  testWidgets('validates required fields and submits POST on create', (tester) async {
    String? sentMethod;
    Map<String, dynamic>? sentBody;
    Listing? result;

    final client = ListingApiClient(
      listEndpoint: Uri.parse('https://example.test/api/v1/listings/'),
      client: MockClient((request) async {
        sentMethod = request.method;
        sentBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(jsonEncode(savedListingJson()), 201);
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await Navigator.push<Listing>(
                  context,
                  MaterialPageRoute(builder: (_) => ListingFormScreen(client: client)),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    // Submit empty form triggers client validation without hitting network.
    final submitBtn = find.text('Buat listing');
    await tester.scrollUntilVisible(submitBtn, 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(submitBtn);
    await tester.pumpAndSettle();
    expect(sentMethod, isNull);
    expect(find.text('Wajib diisi.'), findsWidgets);

    // Scroll back up and fill required fields.
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, 800));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextFormField, 'Nama pakaian *'), 'Kemeja Linen');
    await tester.enterText(find.widgetWithText(TextFormField, 'Harga (Rp) *'), '120000');
    await tester.tap(find.text('Kategori *'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tops').last);
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextFormField, 'Ukuran *'), 'M');
    await tester.tap(find.text('Kondisi *'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Great').last);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(submitBtn, 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(submitBtn);
    await tester.pumpAndSettle();

    expect(sentMethod, 'POST');
    expect(sentBody?['name'], 'Kemeja Linen');
    expect(sentBody?['price'], '120000');
    expect(sentBody?['category'], 'tops');
    expect(sentBody?['size'], 'M');
    expect(sentBody?['condition'], 'great');
    expect(sentBody?['stock'], 1);
    expect(result?.id, 10);
  });

  testWidgets('pre-fills fields on edit and submits PATCH', (tester) async {
    String? sentMethod;
    Uri? sentUri;
    Map<String, dynamic>? sentBody;
    Listing? result;

    final existing = Listing.fromJson(savedListingJson(id: 7, name: 'Jaket Lama', price: '150000.00'));

    final client = ListingApiClient(
      listEndpoint: Uri.parse('https://example.test/api/v1/listings/'),
      client: MockClient((request) async {
        sentMethod = request.method;
        sentUri = request.url;
        sentBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(jsonEncode(savedListingJson(id: 7, name: 'Jaket Baru')), 200);
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await Navigator.push<Listing>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ListingFormScreen(client: client, listing: existing),
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('Edit listing'), findsOneWidget);
    expect(find.text('Jaket Lama'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'Nama pakaian *'), 'Jaket Baru');

    final saveBtn = find.text('Simpan perubahan');
    await tester.scrollUntilVisible(saveBtn, 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(sentMethod, 'PATCH');
    expect(sentUri, Uri.parse('https://example.test/api/v1/listings/7/'));
    expect(sentBody?['name'], 'Jaket Baru');
    expect(result?.name, 'Jaket Baru');
  });

  testWidgets('shows DRF fieldErrors and 409 conflict banner', (tester) async {
    var attempts = 0;
    final existing = Listing.fromJson(savedListingJson(id: 7));

    final client = ListingApiClient(
      listEndpoint: Uri.parse('https://example.test/api/v1/listings/'),
      client: MockClient((_) async {
        attempts++;
        if (attempts == 1) {
          return http.Response(
            jsonEncode({
              'price': ['Harga melebihi batas.'],
            }),
            400,
          );
        }
        return http.Response(jsonEncode({'detail': 'This listing cannot be changed after bidding has started.'}), 409);
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ListingFormScreen(client: client, listing: existing),
      ),
    );
    await tester.pumpAndSettle();

    final saveBtn = find.text('Simpan perubahan');
    await tester.scrollUntilVisible(saveBtn, 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, 800));
    await tester.pumpAndSettle();
    expect(find.text('Harga melebihi batas.'), findsOneWidget);

    await tester.scrollUntilVisible(saveBtn, 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, 800));
    await tester.pumpAndSettle();
    expect(find.text('This listing cannot be changed after bidding has started.'), findsOneWidget);
  });

  testWidgets('handles expired session on submit and lets seller re-authenticate without losing input', (tester) async {
    var attempts = 0;
    var expiredCount = 0;
    var authCount = 0;
    Listing? result;
    final existing = Listing.fromJson(savedListingJson(id: 7, name: 'Jaket Lama'));

    final client = ListingApiClient(
      listEndpoint: Uri.parse('https://example.test/api/v1/listings/'),
      client: MockClient((request) async {
        attempts++;
        if (attempts == 1) {
          return http.Response(jsonEncode({'detail': 'Authentication credentials were not provided.'}), 403);
        }
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(jsonEncode(savedListingJson(id: 7, name: body['name'] as String)), 200);
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await Navigator.push<Listing>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ListingFormScreen(
                      client: client,
                      listing: existing,
                      onAuthenticationExpired: () async => expiredCount++,
                      onAuthenticate: () async {
                        authCount++;
                        return true;
                      },
                    ),
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextFormField, 'Nama pakaian *'), 'Jaket Diedit');
    final saveBtn = find.text('Simpan perubahan');
    await tester.scrollUntilVisible(saveBtn, 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(expiredCount, 1);
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, 800));
    await tester.pumpAndSettle();
    expect(find.text('Sesi login tidak valid atau telah berakhir. Silakan masuk kembali.'), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);

    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(authCount, 1);
    expect(find.text('Jaket Diedit'), findsOneWidget);

    await tester.scrollUntilVisible(saveBtn, 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(result?.name, 'Jaket Diedit');
  });
}
