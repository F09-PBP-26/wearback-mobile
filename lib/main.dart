import 'package:flutter/material.dart';
import 'package:wearback_mobile/core/navigation/module_shell.dart';
import 'package:wearback_mobile/features/account/services/auth_session.dart';
import 'package:wearback_mobile/features/listings/services/listing_service.dart';

void main() {
  runApp(const WearBackApp());
}

class WearBackApp extends StatelessWidget {
  final ListingApiClient? catalogClient;
  final AuthSessionController? authSession;

  const WearBackApp({super.key, this.catalogClient, this.authSession});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WearBack',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF294439)),
        scaffoldBackgroundColor: const Color(0xFFF6F5F0),
        useMaterial3: true,
      ),
      home: ModuleShell(catalogClient: catalogClient, authSession: authSession),
    );
  }
}
