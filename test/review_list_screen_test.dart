import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wearback_mobile/features/reviews/screens/review_list_screen.dart';
import 'package:wearback_mobile/features/reviews/services/review_service.dart';

void main() {
  testWidgets('ReviewListScreen exposes unmerged rating Semantics node', (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      final service = ReviewService(
        listEndpoint: Uri.parse('https://example.test/api/reviews/'),
        get: (_) async => const ReviewResponse(
          200,
          '{"count":1,"next":null,"results":[{"id":1,"product_name":"Jaket","rating":5,"comment":"Bagus","tags":["Rapi"]}]}',
        ),
      );

      await tester.pumpWidget(MaterialApp(home: ReviewListScreen(service: service)));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('Jaket'), 250, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();

      expect(find.text('Jaket'), findsOneWidget);
      expect(find.bySemanticsLabel('5 dari 5 bintang'), findsOneWidget);
    } finally {
      semantics.dispose();
    }
  });
}
