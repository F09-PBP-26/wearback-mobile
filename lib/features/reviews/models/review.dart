class Review {
  final int id;
  final String productName;
  final int rating;
  final String comment;
  final List<String> tags;
  final int? transactionId;
  final int? listingId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const Review({
    required this.id,
    required this.productName,
    required this.rating,
    required this.comment,
    required this.tags,
    this.transactionId,
    this.listingId,
    this.createdAt,
    this.updatedAt,
  });

  factory Review.fromJson(Map<String, dynamic> json) {
    final rating = json['rating'] as int;
    if (rating < 1 || rating > 5) {
      throw const FormatException('Rating tidak valid');
    }
    return Review(
      id: json['id'] as int,
      productName: json['product_name'] as String,
      rating: rating,
      comment: json['comment'] as String,
      tags: List<String>.from(json['tags'] as List),
      transactionId: json['transaction'] as int?,
      listingId: json['listing'] as int?,
      createdAt: json['created_at'] == null ? null : DateTime.parse(json['created_at'] as String),
      updatedAt: json['updated_at'] == null ? null : DateTime.parse(json['updated_at'] as String),
    );
  }
}

class ReviewPage {
  final int count;
  final bool hasNext;
  final List<Review> reviews;

  const ReviewPage({required this.count, required this.hasNext, required this.reviews});

  factory ReviewPage.fromJson(Map<String, dynamic> json) => ReviewPage(
    count: json['count'] as int,
    hasNext: json['next'] != null,
    reviews: (json['results'] as List).map((item) => Review.fromJson(Map<String, dynamic>.from(item as Map))).toList(),
  );
}
