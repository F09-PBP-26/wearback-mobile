import 'package:flutter/material.dart';
import 'package:wearback_mobile/features/reviews/models/review.dart';
import 'package:wearback_mobile/features/reviews/models/review_draft.dart';
import 'package:wearback_mobile/features/reviews/services/review_service.dart';
import 'package:wearback_mobile/features/reviews/widgets/review_widgets.dart';

class ReviewFormScreen extends StatefulWidget {
  final ReviewService service;
  final Review? review;
  final int? transactionId;
  final String productName;

  const ReviewFormScreen({super.key, required this.service, required this.productName, this.review, this.transactionId})
    : assert(review != null || transactionId != null);

  @override
  State<ReviewFormScreen> createState() => _ReviewFormScreenState();
}

class _ReviewFormScreenState extends State<ReviewFormScreen> {
  late final TextEditingController _comment;
  late int _rating;
  late final Set<String> _tags;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _comment = TextEditingController(text: widget.review?.comment ?? '');
    _rating = widget.review?.rating ?? 0;
    _tags = {...?widget.review?.tags};
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final draft = ReviewDraft(rating: _rating, comment: _comment.text, tags: _tags.toList());
    if (draft.validationError != null) {
      setState(() => _error = draft.validationError);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (widget.review != null) {
        await widget.service.update(widget.review!.id, draft);
      } else {
        await widget.service.create(widget.transactionId!, draft);
      }
      if (!mounted) return;
      setState(() => _saving = false);
      Navigator.pop(context, true);
    } on ReviewFailure catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Scaffold(
      backgroundColor: ReviewColors.canvas,
      appBar: AppBar(
        title: Text(widget.review == null ? 'Tulis Ulasan' : 'Ubah Ulasan'),
        backgroundColor: Colors.white,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Pengalamanmu berarti',
                style: TextStyle(fontFamily: 'serif', fontSize: 28, color: ReviewColors.ink),
              ),
              const SizedBox(height: 8),
              const Text(
                'Bantu pembeli lain mengenal kualitas barang dan layanan penjual.',
                style: TextStyle(color: ReviewColors.muted, height: 1.5),
              ),
              const SizedBox(height: 20),
              ReviewPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.productName,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: ReviewColors.ink),
                    ),
                    const SizedBox(height: 6),
                    const Text('Ulasan untuk pembelianmu', style: TextStyle(color: ReviewColors.muted)),
                    const Divider(height: 30),
                    const Text('Rating kamu', style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Wrap(
                      children: List.generate(
                        5,
                        (index) => IconButton(
                          tooltip: '${index + 1} bintang',
                          isSelected: index < _rating,
                          onPressed: _saving ? null : () => setState(() => _rating = index + 1),
                          icon: Icon(
                            index < _rating ? Icons.star_rounded : Icons.star_outline_rounded,
                            size: 32,
                            color: ReviewColors.accent,
                          ),
                        ),
                      ),
                    ),
                    Text(
                      _rating == 0 ? 'Pilih 1–5 bintang' : '$_rating dari 5 bintang',
                      style: const TextStyle(color: ReviewColors.muted),
                    ),
                    const SizedBox(height: 24),
                    const Text('Apa yang paling berkesan?', style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    const Text(
                      'Pilih sorotan yang sesuai (opsional).',
                      style: TextStyle(fontSize: 12, color: ReviewColors.muted),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final tag in reviewTagLabels.entries)
                          FilterChip(
                            label: Text(tag.value),
                            selected: _tags.contains(tag.key),
                            selectedColor: ReviewColors.soft,
                            onSelected: _saving
                                ? null
                                : (selected) => setState(() {
                                    if (selected) {
                                      _tags.add(tag.key);
                                    } else {
                                      _tags.remove(tag.key);
                                    }
                                  }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _comment,
                      enabled: !_saving,
                      minLines: 4,
                      maxLines: 7,
                      maxLength: 500,
                      decoration: InputDecoration(
                        labelText: 'Komentar',
                        alignLabelWithHint: true,
                        hintText: 'Ceritakan kondisi barang dan pengalaman belanjamu…',
                        helperText: _rating == 1 || _rating == 2
                            ? 'Alasan wajib untuk rating 1 atau 2.'
                            : 'Opsional untuk rating 3–5.',
                        helperMaxLines: 2,
                        filled: true,
                        fillColor: ReviewColors.canvas,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                        ),
                      ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _saving ? null : _save,
                        style: FilledButton.styleFrom(
                          backgroundColor: ReviewColors.ink,
                          padding: const EdgeInsets.all(16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: Text(
                          _saving
                              ? 'Menyimpan…'
                              : widget.review == null
                              ? 'Kirim Ulasan'
                              : 'Simpan Perubahan',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
