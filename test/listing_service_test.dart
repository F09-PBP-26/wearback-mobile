import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wearback_mobile/features/listings/models/listing.dart';
import 'package:wearback_mobile/features/listings/services/listing_service.dart';

const endpoint = 'https://wearback.example/api/v1/listings/';

Map<String, dynamic> listingJson({int id = 7, String? contactEmail}) {
  final data = <String, dynamic>{
    'id': id,
    'seller': 3,
    'seller_name': 'Nico',
    'name': 'Vintage coat',
    'description': 'Warm coat',
    'price': '150000.50',
    'image_url': 'https://example.com/coat.png',
    'category': 'outerwear',
    'size': 'M',
    'condition': 'good',
    'brand': '',
    'material': '',
    'style': '',
    'location': '',
    'stock': 1,
    'is_available': true,
    'created_at': '2026-12-05T10:00:00Z',
    'updated_at': '2026-12-05T10:00:00Z',
  };
  if (contactEmail != null) data['contact_email'] = contactEmail;
  return data;
}

void main() {
  test('reads paginated public listings without inventing private contact', () async {
    final client = ListingApiClient(
      listEndpoint: Uri.parse(endpoint),
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.toString(), '$endpoint?page=2');
        expect(request.headers['Accept'], 'application/json');
        return http.Response(
          jsonEncode({
            'count': 21,
            'next': null,
            'previous': '$endpoint?page=1',
            'results': [listingJson()],
          }),
          200,
        );
      }),
    );

    final page = await client.fetchListings(page: 2);
    expect(page.count, 21);
    expect(page.hasNext, false);
    expect(page.hasPrevious, true);
    expect(page.listings.single.price, '150000.50');
    expect(page.listings.single.contactEmail, isNull);
  });

  test('sends search, category, and condition query parameters when provided', () async {
    final seenParams = <Map<String, String>>[];
    final client = ListingApiClient(
      listEndpoint: Uri.parse(endpoint),
      client: MockClient((request) async {
        seenParams.add(request.url.queryParameters);
        return http.Response(
          jsonEncode({
            'count': 1,
            'next': null,
            'previous': null,
            'results': [listingJson()],
          }),
          200,
        );
      }),
    );

    await client.fetchListings(
      page: 1,
      filter: const ListingFilter(search: '  denim  ', category: 'outerwear', condition: 'great'),
    );
    await client.fetchListings(page: 1, filter: const ListingFilter(search: '   '));

    expect(seenParams, [
      {'page': '1', 'search': 'denim', 'category': 'outerwear', 'condition': 'great'},
      {'page': '1'},
    ]);
  });

  test('sends session and CSRF headers for create, update, and delete', () async {
    final methods = <String>[];
    final client = ListingApiClient(
      listEndpoint: Uri.parse(endpoint),
      headersProvider: () async => {'Cookie': 'sessionid=session; csrftoken=token', 'X-CSRFToken': 'token'},
      client: MockClient((request) async {
        methods.add(request.method);
        expect(request.headers['Cookie'], contains('sessionid='));
        expect(request.headers['X-CSRFToken'], 'token');
        if (request.method != 'DELETE') {
          expect(request.headers['Content-Type'], 'application/json');
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['price'], '150000.50');
          expect(body.containsKey('seller'), false);
        }
        if (request.method == 'POST') {
          expect(request.url.toString(), endpoint);
          return http.Response(jsonEncode(listingJson(contactEmail: 'shop@example.com')), 201);
        }
        expect(request.url.toString(), '${endpoint}7/');
        if (request.method == 'PATCH') {
          return http.Response(jsonEncode(listingJson()), 200);
        }
        return http.Response('', 204);
      }),
    );
    const input = ListingInput(
      name: 'Vintage coat',
      price: '150000.50',
      category: 'outerwear',
      size: 'M',
      condition: 'good',
    );

    final created = await client.createListing(input);
    expect(created.contactEmail, 'shop@example.com');
    await client.updateListing(created.id, input);
    await client.deleteListing(created.id);
    expect(methods, ['POST', 'PATCH', 'DELETE']);
  });

  test('preserves DRF validation errors and conflict details', () async {
    final client = ListingApiClient(
      listEndpoint: Uri.parse(endpoint),
      client: MockClient((request) async {
        if (request.method == 'POST') {
          return http.Response('{"name":["This field is required."]}', 400);
        }
        return http.Response('{"detail":"Active bids prevent edits."}', 409);
      }),
    );
    const input = ListingInput(name: '', price: '150000.50', category: 'outerwear', size: 'M', condition: 'good');

    await expectLater(
      client.createListing(input),
      throwsA(
        isA<ListingApiException>().having((error) => error.statusCode, 'status', 400).having(
          (error) => error.fieldErrors['name'],
          'name errors',
          ['This field is required.'],
        ),
      ),
    );
    await expectLater(
      client.deleteListing(7),
      throwsA(
        isA<ListingApiException>()
            .having((error) => error.statusCode, 'status', 409)
            .having((error) => error.message, 'message', 'Active bids prevent edits.'),
      ),
    );
  });

  test('rejects redirects and HTML instead of treating them as JSON', () async {
    final redirectClient = ListingApiClient(
      listEndpoint: Uri.parse(endpoint),
      client: MockClient((request) async => http.Response('', 302)),
    );
    await expectLater(
      redirectClient.fetchListing(7),
      throwsA(
        isA<ListingApiException>()
            .having((error) => error.statusCode, 'status', 302)
            .having((error) => error.isAuthError, 'isAuthError', isTrue),
      ),
    );

    final htmlClient = ListingApiClient(
      listEndpoint: Uri.parse(endpoint),
      client: MockClient((request) async => http.Response('<html>Login</html>', 200)),
    );
    await expectLater(htmlClient.fetchListing(7), throwsA(isA<ListingApiException>()));
  });

  test('sends Referer on unsafe requests and distinguishes auth vs permission 403', () async {
    String? seenReferer;
    final refererClient = ListingApiClient(
      listEndpoint: Uri.parse(endpoint),
      headersProvider: () async => {'Cookie': 'sessionid=s; csrftoken=c', 'X-CSRFToken': 'c'},
      client: MockClient((request) async {
        seenReferer = request.headers['Referer'];
        return http.Response('', 204);
      }),
    );
    await refererClient.deleteListing(7);
    expect(seenReferer, '${endpoint}7/');

    final authErrorClient = ListingApiClient(
      listEndpoint: Uri.parse(endpoint),
      client: MockClient(
        (_) async => http.Response(jsonEncode({'detail': 'Authentication credentials were not provided.'}), 403),
      ),
    );
    await expectLater(
      authErrorClient.deleteListing(7),
      throwsA(
        isA<ListingApiException>()
            .having((e) => e.statusCode, 'statusCode', 403)
            .having((e) => e.isAuthError, 'isAuthError', true)
            .having((e) => e.message, 'message', 'Sesi login tidak valid atau telah berakhir. Silakan masuk kembali.'),
      ),
    );

    final permissionClient = ListingApiClient(
      listEndpoint: Uri.parse(endpoint),
      client: MockClient(
        (_) async => http.Response(jsonEncode({'detail': 'You do not have permission to perform this action.'}), 403),
      ),
    );
    await expectLater(
      permissionClient.deleteListing(7),
      throwsA(
        isA<ListingApiException>()
            .having((e) => e.statusCode, 'statusCode', 403)
            .having((e) => e.isAuthError, 'isAuthError', false)
            .having((e) => e.message, 'message', 'Kamu tidak memiliki izin untuk mengelola listing ini.'),
      ),
    );
  });
}
