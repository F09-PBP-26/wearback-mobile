class AuctionBid {
  final int id;
  final int listingId;
  final String listingName;
  final String listingImage;
  final String bidderName;
  final String amount;
  final String amountDisplay;
  final String status;
  final String statusDisplay;
  final DateTime createdAt;
  final DateTime? approvedAt;

  const AuctionBid({
    required this.id,
    required this.listingId,
    required this.listingName,
    required this.listingImage,
    required this.bidderName,
    required this.amount,
    required this.amountDisplay,
    required this.status,
    required this.statusDisplay,
    required this.createdAt,
    required this.approvedAt,
  });

  factory AuctionBid.fromJson(Map<String, dynamic> json) => AuctionBid(
    id: json['id'] as int,
    listingId: json['listing'] as int,
    listingName: json['listing_name'] as String? ?? '',
    listingImage: json['listing_image'] as String? ?? '',
    bidderName: json['bidder_name'] as String? ?? '',
    amount: json['amount']?.toString() ?? '0',
    amountDisplay: json['amount_display'] as String? ?? '',
    status: json['status'] as String? ?? '',
    statusDisplay: json['status_display'] as String? ?? '',
    createdAt: DateTime.parse(json['created_at'] as String),
    approvedAt: json['approved_at'] == null ? null : DateTime.parse(json['approved_at'] as String),
  );
}

class AuctionListing {
  final int id;
  final int sellerId;
  final String sellerName;
  final String name;
  final String description;
  final String category;
  final String size;
  final String condition;
  final String imageUrl;
  final String startingPrice;
  final String startingPriceDisplay;
  final String currentPrice;
  final String currentPriceDisplay;
  final int totalBids;
  final bool hasPendingBid;
  final bool auctionStarted;
  final DateTime? auctionEndAt;
  final bool auctionEnded;
  final String auctionStatus;
  final bool isSeller;
  final String? winner;
  final List<AuctionBid> bids;

  const AuctionListing({
    required this.id,
    required this.sellerId,
    required this.sellerName,
    required this.name,
    required this.description,
    required this.category,
    required this.size,
    required this.condition,
    required this.imageUrl,
    required this.startingPrice,
    required this.startingPriceDisplay,
    required this.currentPrice,
    required this.currentPriceDisplay,
    required this.totalBids,
    required this.hasPendingBid,
    required this.auctionStarted,
    required this.auctionEndAt,
    required this.auctionEnded,
    required this.auctionStatus,
    required this.isSeller,
    required this.winner,
    required this.bids,
  });

  factory AuctionListing.fromJson(Map<String, dynamic> json) => AuctionListing(
    id: json['id'] as int,
    sellerId: json['seller_id'] as int? ?? 0,
    sellerName: json['seller_name'] as String? ?? '',
    name: json['name'] as String? ?? '',
    description: json['description'] as String? ?? '',
    category: json['category'] as String? ?? '',
    size: json['size'] as String? ?? '',
    condition: json['condition'] as String? ?? '',
    imageUrl: json['image_url'] as String? ?? '',
    startingPrice: json['starting_price']?.toString() ?? '0',
    startingPriceDisplay: json['starting_price_display'] as String? ?? '',
    currentPrice: json['current_price']?.toString() ?? '0',
    currentPriceDisplay: json['current_price_display'] as String? ?? '',
    totalBids: json['total_bids'] as int? ?? 0,
    hasPendingBid: json['has_pending_bid'] as bool? ?? false,
    auctionStarted: json['auction_started'] as bool? ?? false,
    auctionEndAt: json['auction_end_at'] == null ? null : DateTime.parse(json['auction_end_at'] as String),
    auctionEnded: json['auction_ended'] as bool? ?? false,
    auctionStatus: json['auction_status'] as String? ?? 'open',
    isSeller: json['is_seller'] as bool? ?? false,
    winner: json['winner'] as String?,
    bids: (json['bids'] as List<dynamic>? ?? const [])
        .map((item) => AuctionBid.fromJson(item as Map<String, dynamic>))
        .toList(),
  );
}

class AuctionPage {
  final int count;
  final String? next;
  final String? previous;
  final List<AuctionListing> auctions;

  const AuctionPage({required this.count, required this.next, required this.previous, required this.auctions});

  bool get hasNext => next != null;
  bool get hasPrevious => previous != null;

  factory AuctionPage.fromJson(Map<String, dynamic> json) => AuctionPage(
    count: json['count'] as int? ?? 0,
    next: json['next'] as String?,
    previous: json['previous'] as String?,
    auctions: (json['results'] as List<dynamic>)
        .map((item) => AuctionListing.fromJson(item as Map<String, dynamic>))
        .toList(),
  );
}

class AuctionActionResult {
  final String message;
  final AuctionListing auction;
  final AuctionBid bid;

  const AuctionActionResult({required this.message, required this.auction, required this.bid});

  factory AuctionActionResult.fromJson(Map<String, dynamic> json) => AuctionActionResult(
    message: json['message'] as String? ?? 'Permintaan berhasil.',
    auction: AuctionListing.fromJson(json['auction'] as Map<String, dynamic>),
    bid: AuctionBid.fromJson(json['bid'] as Map<String, dynamic>),
  );
}
