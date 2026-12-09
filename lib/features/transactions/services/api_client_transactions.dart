import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:wearback_mobile/core/config/api_config.dart';
import 'package:wearback_mobile/features/transactions/models/order.dart';

class TransactionService {
  TransactionService({required this.get});

  final Future<http.Response> Function(Uri uri) get;

  Future<List<Order>> getTransactionHistory() async {
    final response = await get(ApiConfig.resolveEndpoint('/api/v1/transactions/history/'));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'Gagal mengambil riwayat transaksi: '
        '${response.statusCode} - ${response.body}',
      );
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;

    return decoded.map((item) => Order.fromJson(item as Map<String, dynamic>)).toList();
  }

  void close() {}
}
