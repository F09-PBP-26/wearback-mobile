import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:wearback_mobile/core/config/api_config.dart';
import 'package:wearback_mobile/features/transactions/models/order.dart';

class TransactionService {
  TransactionService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<List<Order>> getTransactionHistory({required String token}) async {
    final response = await _client.get(
      ApiConfig.resolveEndpoint('/api/v1/transactions/history/'),
      headers: {'Accept': 'application/json', 'Authorization': 'Token $token'},
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'Gagal mengambil riwayat transaksi: '
        '${response.statusCode} - ${response.body}',
      );
    }

    final decoded = jsonDecode(response.body) as List<dynamic>;

    return decoded.map((item) => Order.fromJson(item as Map<String, dynamic>)).toList();
  }

  void close() {
    _client.close();
  }
}
