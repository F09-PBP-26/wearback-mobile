import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wearback_mobile/features/account/services/auth_api_client.dart';
import 'package:wearback_mobile/features/account/services/auth_session.dart';
import 'package:wearback_mobile/features/dropoff/screens/dropoff_screen.dart';

void main() {
  testWidgets('renders saved locations and focuses the selected address on the map', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final session = AuthSessionController(
      api: AuthApiClient(
        client: MockClient((request) async {
          expect(request.url.path, '/api/v1/dropoff/');
          return http.Response(
            '[{"id":7,"name":"Rumah","address":"Jl. Anggrek, Depok","latitude":-6.1751,"longitude":106.8650}]',
            200,
          );
        }),
      ),
    );
    addTearDown(session.dispose);

    await tester.pumpWidget(MaterialApp(home: DropoffScreen(session: session)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.ensureVisible(find.text('Rumah'));
    await tester.tap(find.text('Rumah'));
    await tester.pump();

    expect(find.text('Jl. Anggrek, Depok'), findsNWidgets(2));
    expect(find.text('Koordinat: -6.175100, 106.865000'), findsOneWidget);
  });
}
