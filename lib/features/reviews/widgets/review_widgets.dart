import 'package:flutter/material.dart';
import 'package:wearback_mobile/features/reviews/models/review.dart';
import 'package:wearback_mobile/features/reviews/models/review_draft.dart';

class ReviewColors {
  static const ink = Color(0xFF263D30);
  static const muted = Color(0xFF69756B);
  static const canvas = Color(0xFFF5F5F1);
  static const border = Color(0xFFE1E6DF);
  static const soft = Color(0xFFEAF0E8);
  static const accent = Color(0xFF996044);
}

class ReviewPanel extends StatelessWidget {
  final Widget child;
  const ReviewPanel({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: ReviewColors.border),
      boxShadow: const [BoxShadow(color: Color(0x09263D30), blurRadius: 12, offset: Offset(0, 3))],
    ),
    child: child,
  );
}

class ReviewStars extends StatelessWidget {
  final int rating;
  const ReviewStars({super.key, required this.rating});

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: '$rating dari 5 bintang',
    child: ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(
          5,
          (index) => Icon(
            index < rating ? Icons.star_rounded : Icons.star_outline_rounded,
            size: 22,
            color: ReviewColors.accent,
          ),
        ),
      ),
    ),
  );
}

class ReviewCard extends StatelessWidget {
  final Review review;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  const ReviewCard({super.key, required this.review, this.onEdit, this.onDelete});

  @override
  Widget build(BuildContext context) => ReviewPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(color: ReviewColors.soft, borderRadius: BorderRadius.all(Radius.circular(10))),
              child: Padding(
                padding: EdgeInsets.all(10),
                child: Icon(Icons.checkroom, color: ReviewColors.ink),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    review.productName,
                    style: const TextStyle(fontWeight: FontWeight.w600, color: ReviewColors.ink),
                  ),
                  const SizedBox(height: 4),
                  const Text('Pembelian terverifikasi', style: TextStyle(fontSize: 12, color: ReviewColors.muted)),
                ],
              ),
            ),
          ],
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Divider(height: 1, color: ReviewColors.border),
        ),
        Wrap(
          spacing: 12,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ReviewStars(rating: review.rating),
            if (review.createdAt != null)
              Text(reviewDate(review.createdAt!), style: const TextStyle(fontSize: 12, color: ReviewColors.muted)),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          review.comment.isEmpty ? 'Tidak ada komentar tertulis.' : review.comment,
          style: const TextStyle(color: ReviewColors.ink, height: 1.5),
        ),
        if (review.tags.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final tag in review.tags)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(color: ReviewColors.soft, borderRadius: BorderRadius.circular(6)),
                  child: Text(
                    reviewTagLabels[tag] ?? tag,
                    style: const TextStyle(fontSize: 12, color: ReviewColors.ink),
                  ),
                ),
            ],
          ),
        ],
        if (onEdit != null || onDelete != null) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              if (onEdit != null)
                TextButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Ubah'),
                ),
              if (onDelete != null)
                TextButton.icon(
                  onPressed: onDelete,
                  style: TextButton.styleFrom(foregroundColor: const Color(0xFF9C3F21)),
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: const Text('Hapus'),
                ),
            ],
          ),
        ],
      ],
    ),
  );
}

String reviewDate(DateTime date) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
  final local = date.toLocal();
  return '${local.day} ${months[local.month - 1]} ${local.year}';
}
