/// Data minimum pemilih pesanan, dari API riwayat transaksi pengguna aktif.
/// Backend tetap memvalidasi kelayakan penuh (mis. bukan produk sendiri) saat submit.
class ReviewOrder {
  final int id;
  final String orderNumber;
  final String productName;
  final String sellerName;
  final String status;
  final int? listingId;
  final bool hasListingField;

  const ReviewOrder({
    required this.id,
    required this.orderNumber,
    required this.productName,
    required this.sellerName,
    required this.status,
    this.listingId,
    this.hasListingField = false,
  });

  bool get hasLinkedListing => !hasListingField || listingId != null;

  factory ReviewOrder.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as num).toInt();
    final rawOrderNumber = json['order_number']?.toString().trim();
    return ReviewOrder(
      id: id,
      orderNumber: (rawOrderNumber == null || rawOrderNumber.isEmpty) ? '$id' : rawOrderNumber,
      productName: json['item_name'] as String,
      sellerName: json['seller_name'] as String? ?? '',
      status: json['status'] as String,
      listingId: (json['listing'] as num?)?.toInt(),
      hasListingField: json.containsKey('listing'),
    );
  }
}
