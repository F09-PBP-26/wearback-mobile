import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wearback_mobile/features/auctions/screens/auction_browsing_screen.dart';
import 'package:wearback_mobile/features/auctions/services/auction_service.dart';

Map<String, dynamic> auctionJson({int totalBids = 0}) => {
  'id': 7,
  'name': 'Jaket Denim Vintage',
  'description': 'Jaket denim preloved.',
  'category': 'outerwear',
  'size': 'M',
  'condition': 'good',
  'image_url': '',
  'seller_id': 3,
  'seller_name': 'Penjual',
  'starting_price': '285000.00',
  'starting_price_display': 'Rp285.000',
  'current_price': '285000.00',
  'current_price_display': 'Rp285.000',
  'has_pending_bid': false,
  'total_bids': totalBids,
  'auction_started': totalBids > 0,
  'auction_end_at': null,
  'auction_ended': false,
  'auction_status': 'open',
  'is_seller': false,
  'winner': null,
  'bids': <Map<String, dynamic>>[],
};

void main() {
  testWidgets('renders auction cards and opens the auction detail', (tester) async {
    final client = AuctionApiClient(
      endpoint: Uri.parse('https://example.test/api/auctions/'),
      client: MockClient((request) async {
        if (request.url.path == '/api/auctions/7/') {
          return http.Response(jsonEncode(auctionJson()), 200);
        }
        return http.Response(
          jsonEncode({
            'count': 1,
            'next': null,
            'previous': null,
            'results': [auctionJson()],
          }),
          200,
        );
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AuctionBrowsingScreen(client: client)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cari lelang aktif'), findsOneWidget);
    expect(find.text('Jaket Denim Vintage'), findsOneWidget);
    expect(find.text('Rp285.000'), findsOneWidget);
    expect(find.text('Ajukan tawaran'), findsOneWidget);

    await tester.tap(find.text('Jaket Denim Vintage'));
    await tester.pumpAndSettle();
    expect(find.text('Detail lelang'), findsOneWidget);
    expect(
      find.text('Tawaran pertama dapat bernilai berapa pun di atas Rp0 dan harus disetujui penjual.'),
      findsOneWidget,
    );
  });
}
