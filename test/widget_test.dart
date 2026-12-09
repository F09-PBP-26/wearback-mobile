import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wearback_mobile/features/account/screens/account_screen.dart';
import 'package:wearback_mobile/features/account/services/auth_api_client.dart';
import 'package:wearback_mobile/features/account/services/auth_session.dart';
import 'package:wearback_mobile/features/auctions/screens/auction_browsing_screen.dart';
import 'package:wearback_mobile/features/dropoff/screens/dropoff_screen.dart';
import 'package:wearback_mobile/features/listings/screens/catalog_screen.dart';
import 'package:wearback_mobile/features/listings/services/listing_service.dart';
import 'package:wearback_mobile/features/reviews/screens/review_list_screen.dart';
import 'package:wearback_mobile/features/transactions/screens/transaction_history_screen.dart';
import 'package:wearback_mobile/main.dart';

void main() {
  testWidgets('guest account opens registration and switches to login', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final catalogClient = ListingApiClient(
      listEndpoint: Uri.parse('https://example.test/api/v1/listings/'),
      client: MockClient((_) async => http.Response('{"count":0,"next":null,"previous":null,"results":[]}', 200)),
    );
    addTearDown(catalogClient.close);
    final session = AuthSessionController(
      api: AuthApiClient(client: MockClient((_) async => http.Response('{}', 200))),
    );
    addTearDown(session.dispose);

    await tester.pumpWidget(WearBackApp(catalogClient: catalogClient, authSession: session));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Akun'));
    await tester.pumpAndSettle();

    expect(find.text('Selamat datang di WearBack'), findsOneWidget);
    await tester.tap(find.text('Belum punya akun? Daftar'));
    await tester.pumpAndSettle();
    expect(find.text('Nama depan'), findsOneWidget);
    expect(find.text('Buat akun'), findsNWidgets(2));

    await tester.ensureVisible(find.text('Sudah punya akun? Masuk'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sudah punya akun? Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('Email atau username'), findsOneWidget);
    expect(find.text('Masuk'), findsNWidgets(2));
  });

  testWidgets('Bottom navbar switches tabs and Account opens Reviews and Drop-off', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final catalogClient = ListingApiClient(
      listEndpoint: Uri.parse('https://example.test/api/v1/listings/'),
      client: MockClient((_) async => http.Response('{"count":0,"next":null,"previous":null,"results":[]}', 200)),
    );
    final session = AuthSessionController(
      api: AuthApiClient(
        client: MockClient((request) async {
          if (request.url.path == '/api/auth/login/') {
            return http.Response(
              '{"status":true,"user":{"id":12,"username":"alya","email":"alya@example.com","first_name":"Alya","last_name":"Wijaya","full_name":"Alya Wijaya","location":"Depok"}}',
              200,
              headers: {'set-cookie': 'sessionid=test-session; Path=/; HttpOnly, csrftoken=test-csrf; Path=/'},
            );
          }
          if (request.url.path == '/api/auth/profile/') {
            return http.Response(
              '{"status":true,"user":{"id":12,"username":"alya","email":"alya@example.com","first_name":"Alya","last_name":"Wijaya","full_name":"Alya Wijaya","location":"Depok"}}',
              200,
            );
          }
          if (request.url.path == '/api/reviews/') {
            return http.Response('{"count":0,"next":null,"previous":null,"results":[]}', 200);
          }
          return http.Response('{}', 200);
        }),
      ),
    );
    await session.login(email: 'alya@example.com', password: 'password');
    addTearDown(session.dispose);
    await tester.pumpWidget(WearBackApp(catalogClient: catalogClient, authSession: session));
    await tester.pumpAndSettle();

    expect(find.byType(Drawer), findsNothing);
    expect(find.byType(AppBar), findsNothing);
    expect(find.byType(CatalogScreen), findsOneWidget);

    const tabs = <({String label, String? appBarTitle, Type screen})>[
      (label: 'Lelang', appBarTitle: null, screen: AuctionBrowsingScreen),
      (label: 'Pesanan', appBarTitle: 'Transaksi & Riwayat', screen: TransactionHistoryScreen),
      (label: 'Akun', appBarTitle: null, screen: AccountScreen),
      (label: 'Katalog', appBarTitle: null, screen: CatalogScreen),
    ];

    for (final tab in tabs) {
      await tester.tap(find.text(tab.label));
      await tester.pumpAndSettle();

      expect(find.byType(tab.screen), findsOneWidget);
      if (tab.appBarTitle == null) {
        expect(find.byType(AppBar), findsNothing);
        if (tab.screen == AuctionBrowsingScreen) {
          expect(find.text('Cari lelang aktif'), findsOneWidget);
        }
      } else {
        expect(find.widgetWithText(AppBar, tab.appBarTitle!), findsOneWidget);
      }
    }

    await tester.tap(find.text('Akun'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Ulasan & Rating'));
    await tester.tap(find.text('Ulasan & Rating'));
    await tester.pumpAndSettle();
    expect(find.byType(ReviewListScreen), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(AccountScreen), findsOneWidget);

    await tester.ensureVisible(find.text('Lokasi drop-off'));
    await tester.tap(find.text('Lokasi drop-off'));
    await tester.pumpAndSettle();
    expect(find.byType(DropoffScreen), findsOneWidget);
  });
}
