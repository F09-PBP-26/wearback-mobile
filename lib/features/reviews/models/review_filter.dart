import 'package:wearback_mobile/features/reviews/models/review.dart';

enum ReviewSort { newest, oldest, highest }

List<Review> filterReviews(
  List<Review> reviews, {
  String query = '',
  int? rating,
  ReviewSort sort = ReviewSort.newest,
}) {
  final search = query.trim().toLowerCase();
  final result = reviews.where((review) {
    return (rating == null || review.rating == rating) &&
        (search.isEmpty || '${review.productName} ${review.comment}'.toLowerCase().contains(search));
  }).toList();
  result.sort((a, b) {
    if (sort == ReviewSort.highest && a.rating != b.rating) return b.rating.compareTo(a.rating);
    final date = (b.createdAt ?? DateTime(1970)).compareTo(a.createdAt ?? DateTime(1970));
    final newest = date == 0 ? b.id.compareTo(a.id) : date;
    return sort == ReviewSort.oldest ? -newest : newest;
  });
  return result;
}
