import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wearback_mobile/features/account/screens/account_screen.dart';
import 'package:wearback_mobile/features/dropoff/screens/dropoff_screen.dart';
import 'package:wearback_mobile/features/listings/screens/catalog_screen.dart';
import 'package:wearback_mobile/features/listings/services/listing_service.dart';
import 'package:wearback_mobile/features/reviews/screens/review_list_screen.dart';
import 'package:wearback_mobile/features/transactions/screens/transaction_history_screen.dart';
import 'package:wearback_mobile/main.dart';

void main() {
  testWidgets('Drawer opens each module in the current README scope', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final catalogClient = ListingApiClient(
      listEndpoint: Uri.parse('https://example.test/api/v1/listings/'),
      client: MockClient((_) async => http.Response('{"count":0,"next":null,"previous":null,"results":[]}', 200)),
    );
    await tester.pumpWidget(WearBackApp(catalogClient: catalogClient));

    const modules = {
      'Autentikasi, Profil & Auction': AccountScreen,
      'Katalog & Listing Pakaian': CatalogScreen,
      'Ulasan & Rating Penjual': ReviewListScreen,
      'Transaksi & Riwayat': TransactionHistoryScreen,
      'Lokasi Drop-off & Pengiriman': DropoffScreen,
    };
    final scaffold = tester.state<ScaffoldState>(find.byType(Scaffold));
    final drawer = find.byType(Drawer);
    for (final module in modules.entries) {
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      expect(scaffold.isDrawerOpen, isTrue);

      final menu = find.descendant(of: drawer, matching: find.text(module.key));
      await tester.ensureVisible(menu);
      await tester.tap(menu);
      await tester.pumpAndSettle();

      expect(scaffold.isDrawerOpen, isFalse);
      expect(find.widgetWithText(AppBar, module.key), findsOneWidget);
      expect(find.byType(module.value), findsOneWidget);
    }
  });
}
