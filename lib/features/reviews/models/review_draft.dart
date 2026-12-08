/// Nilai tag dikirim sesuai kontrak Django; label aplikasi tetap bahasa Indonesia.
const reviewTagLabels = {
  'Quality': 'Kualitas',
  'Description': 'Kesesuaian deskripsi',
  'Delivery': 'Pengiriman',
  'Packaging': 'Pengemasan',
};

class ReviewDraft {
  final int rating;
  final String comment;
  final List<String> tags;

  const ReviewDraft({required this.rating, required this.comment, this.tags = const []});

  String? get validationError {
    if (rating < 1 || rating > 5) return 'Pilih rating 1 sampai 5 bintang.';
    if (comment.trim().runes.length > 500) return 'Komentar maksimal 500 karakter.';
    if (rating <= 2 && comment.trim().isEmpty) return 'Tuliskan alasan kamu memberikan rating 1 atau 2.';
    if (tags.toSet().length != tags.length || tags.any((tag) => !reviewTagLabels.containsKey(tag))) {
      return 'Pilihan sorotan ulasan tidak valid.';
    }
    return null;
  }

  Map<String, List<String>> toForm() => {
    'rating': ['$rating'],
    'comment': [comment.trim()],
    'tags': tags,
  };
}
