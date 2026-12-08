import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wearback_mobile/features/account/screens/account_screen.dart';
import 'package:wearback_mobile/features/auctions/screens/auction_browsing_screen.dart';
import 'package:wearback_mobile/features/dropoff/screens/dropoff_screen.dart';
import 'package:wearback_mobile/features/listings/screens/catalog_screen.dart';
import 'package:wearback_mobile/features/listings/services/listing_service.dart';
import 'package:wearback_mobile/features/reviews/screens/review_list_screen.dart';
import 'package:wearback_mobile/features/transactions/screens/transaction_history_screen.dart';
import 'package:wearback_mobile/main.dart';

void main() {
  testWidgets('Bottom navbar switches tabs and Account opens Reviews and Drop-off', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final catalogClient = ListingApiClient(
      listEndpoint: Uri.parse('https://example.test/api/v1/listings/'),
      client: MockClient((_) async => http.Response('{"count":0,"next":null,"previous":null,"results":[]}', 200)),
    );
    await tester.pumpWidget(WearBackApp(catalogClient: catalogClient));
    await tester.pumpAndSettle();

    expect(find.byType(Drawer), findsNothing);
    expect(find.byType(AppBar), findsNothing);
    expect(find.byType(CatalogScreen), findsOneWidget);

    const tabs = <({String label, String? appBarTitle, Type screen})>[
      (label: 'Lelang', appBarTitle: 'Lelang', screen: AuctionBrowsingScreen),
      (label: 'Pesanan', appBarTitle: 'Transaksi & Riwayat', screen: TransactionHistoryScreen),
      (label: 'Akun', appBarTitle: 'Akun & Profil', screen: AccountScreen),
      (label: 'Katalog', appBarTitle: null, screen: CatalogScreen),
    ];

    for (final tab in tabs) {
      await tester.tap(find.text(tab.label));
      await tester.pumpAndSettle();

      expect(find.byType(tab.screen), findsOneWidget);
      if (tab.appBarTitle == null) {
        expect(find.byType(AppBar), findsNothing);
      } else {
        expect(find.widgetWithText(AppBar, tab.appBarTitle!), findsOneWidget);
      }
    }

    await tester.tap(find.text('Akun'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ulasan & Rating Penjual'));
    await tester.pumpAndSettle();
    expect(find.byType(ReviewListScreen), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(AccountScreen), findsOneWidget);

    await tester.tap(find.text('Lokasi Drop-off & Pengiriman'));
    await tester.pumpAndSettle();
    expect(find.byType(DropoffScreen), findsOneWidget);
  });
}
