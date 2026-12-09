/// Data minimum pemilih pesanan, dari API riwayat transaksi pengguna aktif.
/// API belum mengekspos listing/kelayakan; backend memvalidasinya saat submit.
class ReviewOrder {
  final int id;
  final String orderNumber;
  final String productName;
  final String sellerName;
  final String status;

  const ReviewOrder({
    required this.id,
    required this.orderNumber,
    required this.productName,
    required this.sellerName,
    required this.status,
  });

  factory ReviewOrder.fromJson(Map<String, dynamic> json) => ReviewOrder(
    id: json['id'] as int,
    orderNumber: json['order_number'].toString(),
    productName: json['item_name'] as String,
    sellerName: json['seller_name'] as String? ?? '',
    status: json['status'] as String,
  );
}
