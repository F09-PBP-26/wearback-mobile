import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wearback_mobile/features/auctions/screens/seller_auctions_screen.dart';
import 'package:wearback_mobile/features/auctions/services/auction_service.dart';

void main() {
  testWidgets('loads seller activity and shows both auction tabs', (tester) async {
    final client = AuctionApiClient(
      endpoint: Uri.parse('https://example.test/api/auctions/'),
      client: MockClient((request) async {
        return http.Response(jsonEncode({'count': 0, 'next': null, 'previous': null, 'results': <dynamic>[]}), 200);
      }),
    );

    await tester.pumpWidget(MaterialApp(home: SellerAuctionsScreen(client: client, authenticated: true)));
    await tester.pumpAndSettle();

    expect(find.text('Tawaran saya'), findsOneWidget);
    expect(find.text('Kamu belum mengajukan tawaran.'), findsOneWidget);
    await tester.tap(find.text('Perlu disetujui'));
    await tester.pumpAndSettle();
    expect(find.text('Tidak ada tawaran yang menunggu persetujuan.'), findsOneWidget);
  });
}
