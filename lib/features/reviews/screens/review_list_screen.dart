import 'package:flutter/material.dart';
import 'package:wearback_mobile/features/reviews/models/review.dart';
import 'package:wearback_mobile/features/reviews/models/review_filter.dart';
import 'package:wearback_mobile/features/reviews/screens/review_form_screen.dart';
import 'package:wearback_mobile/features/reviews/screens/review_order_screen.dart';
import 'package:wearback_mobile/features/reviews/services/review_service.dart';
import 'package:wearback_mobile/features/reviews/widgets/review_widgets.dart';

class ReviewListScreen extends StatefulWidget {
  final ReviewService? service;
  const ReviewListScreen({super.key, this.service});
  @override
  State<ReviewListScreen> createState() => _ReviewListScreenState();
}

class _ReviewListScreenState extends State<ReviewListScreen> {
  final _search = TextEditingController();
  List<Review> _reviews = [];
  String? _error;
  bool _loading = false;
  bool _deleting = false;
  int? _rating;
  ReviewSort _sort = ReviewSort.newest;
  int _request = 0;
  int _page = 1;
  static const _pageSize = 10;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ReviewListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.service != widget.service) {
      _reviews = [];
      _load();
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final request = ++_request;
    final service = widget.service;
    setState(() {
      _loading = service != null;
      _error = null;
    });
    if (service == null) return;
    try {
      final data = await service.fetchAll();
      if (!mounted || request != _request) return;
      setState(() {
        _reviews = data;
        _page = 1;
        _loading = false;
      });
    } on ReviewFailure catch (error) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    }
  }

  Future<void> _edit(Review review) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ReviewFormScreen(service: widget.service!, review: review, productName: review.productName),
      ),
    );
    if (!mounted || changed != true) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ulasan berhasil diperbarui.')));
    await _load();
  }

  Future<void> _create() async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => ReviewOrderScreen(service: widget.service!)),
    );
    if (!mounted || changed != true) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ulasan berhasil dikirim.')));
    await _load();
  }

  Future<void> _delete(Review review) async {
    if (_deleting) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus ulasan?'),
        content: Text('Ulasan untuk ${review.productName} akan dihapus. Tindakan ini tidak dapat dibatalkan.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hapus Ulasan')),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => _deleting = true);
    try {
      await widget.service!.delete(review.id);
      if (!mounted) return;
      setState(() {
        _reviews = _reviews.where((item) => item.id != review.id).toList();
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ulasan berhasil dihapus.')));
      await _load();
    } on ReviewFailure catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ReviewColors.canvas,
    appBar: AppBar(title: const Text('Ulasan & Rating'), backgroundColor: Colors.white),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Ulasan Saya',
                style: TextStyle(fontFamily: 'serif', fontSize: 30, color: ReviewColors.ink),
              ),
              const SizedBox(height: 8),
              const Text(
                'Pembelianmu, cerita jujurmu. Kelola ulasan yang kamu tulis.',
                style: TextStyle(color: ReviewColors.muted, height: 1.5),
              ),
              const SizedBox(height: 16),
              if (widget.service?.canChooseOrder ?? false) ...[
                FilledButton.icon(
                  onPressed: _loading || _deleting ? null : _create,
                  style: FilledButton.styleFrom(backgroundColor: ReviewColors.ink),
                  icon: const Icon(Icons.rate_review_outlined, size: 18),
                  label: const Text('Tulis Ulasan'),
                ),
                const SizedBox(height: 16),
              ],
              if (widget.service == null)
                const ReviewPanel(child: Text('Silakan masuk melalui menu Akun untuk melihat ulasan kamu.'))
              else if (_loading)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                ReviewPanel(
                  child: Column(
                    children: [
                      const Icon(Icons.cloud_off_outlined, color: ReviewColors.muted, size: 36),
                      const SizedBox(height: 12),
                      Text(_error!, textAlign: TextAlign.center),
                      TextButton(onPressed: _load, child: const Text('Coba lagi')),
                    ],
                  ),
                )
              else
                ..._results(),
            ],
          ),
        ),
      ),
    ),
  );

  List<Widget> _results() {
    final filtered = filterReviews(_reviews, query: _search.text, rating: _rating, sort: _sort);
    final pages = (filtered.length / _pageSize).ceil().clamp(1, 100000);
    final visible = filtered.skip((_page - 1) * _pageSize).take(_pageSize);
    final average = _reviews.isEmpty
        ? '—'
        : (_reviews.fold<int>(0, (sum, review) => sum + review.rating) / _reviews.length).toStringAsFixed(1);
    return [
      ReviewPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'RATING YANG KAMU BERIKAN',
              style: TextStyle(fontSize: 11, letterSpacing: 1, color: ReviewColors.muted),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '★ $average',
                  style: const TextStyle(fontSize: 32, fontFamily: 'serif', color: ReviewColors.ink),
                ),
                Text('${_reviews.length} ulasan ditulis', style: const TextStyle(color: ReviewColors.muted)),
              ],
            ),
            const SizedBox(height: 12),
            for (var star = 5; star >= 1; star--)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Text('$star', style: const TextStyle(fontSize: 12)),
                    const SizedBox(width: 4),
                    const Icon(Icons.star_rounded, size: 14, color: ReviewColors.accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: LinearProgressIndicator(
                        value: _reviews.isEmpty ? 0 : _reviews.where((r) => r.rating == star).length / _reviews.length,
                        backgroundColor: ReviewColors.soft,
                        color: ReviewColors.ink,
                        minHeight: 6,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    SizedBox(
                      width: 32,
                      child: Text('${_reviews.where((r) => r.rating == star).length}', textAlign: TextAlign.end),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      TextField(
        controller: _search,
        onChanged: (_) => setState(() => _page = 1),
        decoration: InputDecoration(
          hintText: 'Cari produk atau komentar',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _search.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Hapus pencarian',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() {
                    _search.clear();
                    _page = 1;
                  }),
                ),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: const BorderSide(color: ReviewColors.border),
          ),
        ),
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          ChoiceChip(
            label: const Text('Semua'),
            selected: _rating == null,
            onSelected: (_) => setState(() {
              _rating = null;
              _page = 1;
            }),
          ),
          for (var star = 5; star >= 1; star--)
            ChoiceChip(
              label: Text('★ $star'),
              selected: _rating == star,
              onSelected: (selected) => setState(() {
                _rating = selected ? star : null;
                _page = 1;
              }),
            ),
        ],
      ),
      const SizedBox(height: 8),
      DropdownButtonFormField<ReviewSort>(
        initialValue: _sort,
        decoration: const InputDecoration(labelText: 'Urutkan', border: OutlineInputBorder()),
        items: const [
          DropdownMenuItem(value: ReviewSort.newest, child: Text('Terbaru')),
          DropdownMenuItem(value: ReviewSort.oldest, child: Text('Terlama')),
          DropdownMenuItem(value: ReviewSort.highest, child: Text('Rating tertinggi')),
        ],
        onChanged: (value) => setState(() {
          _sort = value!;
          _page = 1;
        }),
      ),
      const SizedBox(height: 16),
      Text('${filtered.length} ulasan ditemukan', style: const TextStyle(color: ReviewColors.muted)),
      const SizedBox(height: 12),
      if (_deleting) const LinearProgressIndicator(),
      if (filtered.isEmpty)
        ReviewPanel(
          child: Column(
            children: [
              const Icon(Icons.rate_review_outlined, size: 40, color: ReviewColors.muted),
              const SizedBox(height: 12),
              Text(
                _reviews.isEmpty ? 'Belum ada ulasan' : 'Tidak ada ulasan yang cocok',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Text(
                _reviews.isEmpty
                    ? 'Kamu dapat menulis ulasan setelah pesanan selesai.'
                    : 'Coba kata kunci atau rating lain.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      for (final review in visible)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: ReviewCard(
            review: review,
            onEdit: (widget.service!.canWrite && !_deleting) ? () => _edit(review) : null,
            onDelete: (widget.service!.canWrite && !_deleting) ? () => _delete(review) : null,
          ),
        ),
      if (pages > 1)
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton(
              onPressed: _page > 1 ? () => setState(() => _page--) : null,
              child: const Text('Sebelumnya'),
            ),
            Text('Halaman $_page dari $pages'),
            OutlinedButton(
              onPressed: _page < pages ? () => setState(() => _page++) : null,
              child: const Text('Berikutnya'),
            ),
          ],
        ),
    ];
  }
}
