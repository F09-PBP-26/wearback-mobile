import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wearback_mobile/features/auctions/screens/auction_detail_screen.dart';
import 'package:wearback_mobile/features/auctions/services/auction_service.dart';

const endpoint = 'https://wearback.example/api/auctions/';

Map<String, dynamic> auctionJson({int id = 7, int totalBids = 0, bool pending = false}) => {
  'id': id,
  'name': 'Jaket Denim',
  'description': 'Kondisi baik',
  'category': 'outerwear',
  'size': 'M',
  'condition': 'good',
  'image_url': 'https://example.com/jacket.png',
  'seller_id': 3,
  'seller_name': 'Penjual',
  'starting_price': '285000.00',
  'starting_price_display': 'Rp285.000',
  'current_price': totalBids == 0 ? '285000.00' : '300000.00',
  'current_price_display': totalBids == 0 ? 'Rp285.000' : 'Rp300.000',
  'has_pending_bid': pending,
  'total_bids': totalBids,
  'auction_started': totalBids > 0,
  'auction_end_at': totalBids > 0 ? '2026-12-06T10:00:00Z' : null,
  'auction_ended': false,
  'auction_status': pending
      ? 'awaiting_approval'
      : totalBids > 0
      ? 'live'
      : 'open',
  'is_seller': false,
  'winner': null,
  'bids': <Map<String, dynamic>>[],
};

Map<String, dynamic> bidJson({int id = 11, String status = 'pending'}) => {
  'id': id,
  'listing': 7,
  'listing_name': 'Jaket Denim',
  'listing_image': 'https://example.com/jacket.png',
  'bidder_name': 'Pembeli',
  'amount': '1.00',
  'amount_display': 'Rp1',
  'status': status,
  'status_display': status == 'pending' ? 'Menunggu persetujuan penjual' : 'Disetujui',
  'created_at': '2026-12-05T10:00:00Z',
  'approved_at': status == 'pending' ? null : '2026-12-05T10:00:00Z',
};

Map<String, dynamic> actionJson({bool pending = false}) => {
  'status': true,
  'message': pending ? 'Tawaran menunggu persetujuan.' : 'Tawaran berhasil diajukan.',
  'auction': auctionJson(totalBids: pending ? 0 : 1, pending: pending),
  'bid': bidJson(status: pending ? 'pending' : 'approved'),
};

void main() {
  test('fetches paginated auctions with search, category, sort, and session headers', () async {
    final client = AuctionApiClient(
      endpoint: Uri.parse(endpoint),
      headersProvider: () async => {'Cookie': 'sessionid=session', 'X-CSRFToken': 'csrf'},
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.queryParameters, {
          'page': '2',
          'ordering': 'price_ascending',
          'search': 'Jaket',
          'category': 'outerwear',
        });
        expect(request.headers['Cookie'], 'sessionid=session');
        expect(request.headers['X-CSRFToken'], 'csrf');
        return http.Response(
          jsonEncode({
            'count': 21,
            'next': null,
            'previous': '$endpoint?page=1',
            'results': [auctionJson()],
          }),
          200,
        );
      }),
    );

    final page = await client.fetchAuctions(
      page: 2,
      search: ' Jaket ',
      category: 'outerwear',
      ordering: 'price_ascending',
    );
    expect(page.count, 21);
    expect(page.hasPrevious, isTrue);
    expect(page.auctions.single.startingPrice, '285000.00');
    expect(page.auctions.single.auctionStatus, 'open');
  });

  test('submits any positive first offer without applying the listing price as a minimum', () async {
    final client = AuctionApiClient(
      endpoint: Uri.parse(endpoint),
      headersProvider: () async => {'Cookie': 'sessionid=session', 'X-CSRFToken': 'csrf'},
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/auctions/7/bid/');
        expect(jsonDecode(request.body), {'amount': '0.01'});
        return http.Response(jsonEncode(actionJson(pending: true)), 201);
      }),
    );

    final result = await client.submitBid(7, '0.01');
    expect(result.bid.status, 'pending');
    expect(result.auction.hasPendingBid, isTrue);
  });

  test('reads my bids and sends seller approval decision', () async {
    final client = AuctionApiClient(
      endpoint: Uri.parse(endpoint),
      client: MockClient((request) async {
        if (request.url.path == '/api/auctions/my-bids/') {
          final page = request.url.queryParameters['page'];
          return http.Response(
            jsonEncode({
              'count': 2,
              'next': page == '1' ? '${endpoint}my-bids/?page=2' : null,
              'previous': null,
              'results': [bidJson(id: page == '1' ? 11 : 12)],
            }),
            200,
          );
        }
        if (request.url.path == '/api/auctions/seller-auctions/') {
          final page = request.url.queryParameters['page'];
          return http.Response(
            jsonEncode({
              'count': 2,
              'next': page == '1' ? '${endpoint}seller-auctions/?page=2' : null,
              'previous': null,
              'results': [auctionJson(id: page == '1' ? 7 : 8)],
            }),
            200,
          );
        }
        expect(request.method, 'POST');
        expect(request.url.path, '/api/auctions/7/offers/11/decision/');
        expect(jsonDecode(request.body), {'decision': 'approve'});
        return http.Response(jsonEncode(actionJson()), 200);
      }),
    );

    final bids = await client.fetchMyBidRecords();
    expect(bids.map((bid) => bid.id), [11, 12]);
    expect(bids.first.listingName, 'Jaket Denim');
    expect(bids.first.status, 'pending');
    final sellerAuctions = await client.fetchAllSellerAuctions();
    expect(sellerAuctions.map((auction) => auction.id), [7, 8]);
    final decision = await client.decideOffer(7, 11, approve: true);
    expect(decision.bid.status, 'approved');
  });

  test('reports API validation errors and rejects HTML success bodies', () async {
    final validationClient = AuctionApiClient(
      endpoint: Uri.parse(endpoint),
      client: MockClient((_) async => http.Response('{"message":"Tawaran harus lebih tinggi."}', 400)),
    );
    await expectLater(
      validationClient.submitBid(7, '1'),
      throwsA(
        isA<AuctionApiException>()
            .having((error) => error.statusCode, 'status', 400)
            .having((error) => error.message, 'message', 'Tawaran harus lebih tinggi.'),
      ),
    );

    final htmlClient = AuctionApiClient(
      endpoint: Uri.parse(endpoint),
      client: MockClient((_) async => http.Response('<html>Login</html>', 200)),
    );
    await expectLater(htmlClient.fetchAuction(7), throwsA(isA<AuctionApiException>()));

    final nestedErrorsClient = AuctionApiClient(
      endpoint: Uri.parse(endpoint),
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'status': false,
            'errors': {
              'amount': ['Nominal tawaran tidak valid.'],
            },
          }),
          400,
        ),
      ),
    );
    addTearDown(nestedErrorsClient.close);
    await expectLater(
      nestedErrorsClient.submitBid(7, '0'),
      throwsA(
        isA<AuctionApiException>()
            .having((error) => error.statusCode, 'status', 400)
            .having((error) => error.message, 'message', 'Nominal tawaran tidak valid.')
            .having((error) => error.fieldErrors['amount'], 'amount errors', ['Nominal tawaran tidak valid.']),
      ),
    );
  });

  test('sends Referer on mutating requests and distinguishes business 403 from auth 403', () async {
    String? seenReferer;
    final refererClient = AuctionApiClient(
      endpoint: Uri.parse(endpoint),
      client: MockClient((request) async {
        seenReferer = request.headers['Referer'];
        return http.Response(jsonEncode(actionJson(pending: true)), 201);
      }),
    );
    addTearDown(refererClient.close);
    await refererClient.submitBid(7, '10000');
    expect(seenReferer, '${endpoint}7/bid/');

    final business403 = AuctionApiClient(
      endpoint: Uri.parse(endpoint),
      client: MockClient((_) async => http.Response('{"message":"Penjual tidak dapat menawar barang sendiri."}', 403)),
    );
    addTearDown(business403.close);
    await expectLater(
      business403.submitBid(7, '10000'),
      throwsA(
        isA<AuctionApiException>()
            .having((e) => e.statusCode, 'statusCode', 403)
            .having((e) => e.isAuthError, 'isAuthError', isFalse)
            .having((e) => e.message, 'message', 'Penjual tidak dapat menawar barang sendiri.'),
      ),
    );
  });

  test('stops pagination if server repeats pages without progress', () async {
    final stalledClient = AuctionApiClient(
      endpoint: Uri.parse(endpoint),
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'count': 1,
            'next': '${endpoint}my-bids/?page=2',
            'results': [bidJson(id: 11)],
          }),
          200,
        ),
      ),
    );
    addTearDown(stalledClient.close);

    await expectLater(stalledClient.fetchMyBidRecords(), throwsA(isA<AuctionApiException>()));
  });

  test('parseAuctionBidAmount handles Indonesian thousands separators and decimals', () {
    expect(parseAuctionBidAmount('150.000'), '150000');
    expect(parseAuctionBidAmount('1.500.000'), '1500000');
    expect(parseAuctionBidAmount('150.000,50'), '150000.50');
    expect(parseAuctionBidAmount('0.01'), '0.01');
    expect(parseAuctionBidAmount('250000'), '250000');
    expect(parseAuctionBidAmount('150.000.00'), isNull);
    expect(parseAuctionBidAmount(''), isNull);
  });
}
