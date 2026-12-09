import 'package:flutter/material.dart';
import 'package:wearback_mobile/features/reviews/models/review_order.dart';
import 'package:wearback_mobile/features/reviews/screens/review_form_screen.dart';
import 'package:wearback_mobile/features/reviews/services/review_service.dart';
import 'package:wearback_mobile/features/reviews/widgets/review_widgets.dart';

class ReviewOrderScreen extends StatefulWidget {
  final ReviewService service;
  const ReviewOrderScreen({super.key, required this.service});

  @override
  State<ReviewOrderScreen> createState() => _ReviewOrderScreenState();
}

class _ReviewOrderScreenState extends State<ReviewOrderScreen> {
  List<ReviewOrder> _orders = [];
  bool _loading = true;
  String? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final orders = await widget.service.fetchCompletedOrders();
      final reviews = await widget.service.fetchAll();
      final reviewed = reviews.map((review) => review.transactionId).toSet();
      if (!mounted || request != _request) return;
      setState(() {
        _orders = orders.where((order) => !reviewed.contains(order.id)).toList();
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

  Future<void> _write(ReviewOrder order) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ReviewFormScreen(service: widget.service, transactionId: order.id, productName: order.productName),
      ),
    );
    if (!mounted || changed != true) return;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ReviewColors.canvas,
    appBar: AppBar(title: const Text('Pilih Pesanan'), backgroundColor: Colors.white),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Bagaimana belanjamu?',
                style: TextStyle(fontFamily: 'serif', fontSize: 28, color: ReviewColors.ink),
              ),
              const SizedBox(height: 8),
              const Text(
                'Pilih pesanan selesai yang belum kamu ulas. Pesanan harus memiliki produk terkait dan bukan produk milikmu sendiri.',
                style: TextStyle(color: ReviewColors.muted, height: 1.5),
              ),
              const SizedBox(height: 20),
              if (_loading)
                const Center(child: CircularProgressIndicator())
              else if (_error != null)
                ReviewPanel(
                  child: Column(
                    children: [
                      Text(_error!, textAlign: TextAlign.center),
                      TextButton(onPressed: _load, child: const Text('Coba lagi')),
                    ],
                  ),
                )
              else if (_orders.isEmpty)
                const ReviewPanel(
                  child: Column(
                    children: [
                      Icon(Icons.receipt_long_outlined, size: 40, color: ReviewColors.muted),
                      SizedBox(height: 12),
                      Text('Belum ada pesanan untuk diulas.', style: TextStyle(fontWeight: FontWeight.w600)),
                      SizedBox(height: 8),
                      Text(
                        'Pesananmu belum selesai atau semua pesanan selesai sudah diulas.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              else
                for (final order in _orders)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: ReviewPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 12,
                            runSpacing: 6,
                            children: [
                              Text('Pesanan ${order.orderNumber}', style: const TextStyle(fontWeight: FontWeight.w600)),
                              const Text('✓ Selesai', style: TextStyle(color: ReviewColors.ink)),
                            ],
                          ),
                          const Divider(height: 24),
                          Text(
                            order.productName,
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: ReviewColors.ink),
                          ),
                          if (order.sellerName.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(order.sellerName, style: const TextStyle(color: ReviewColors.muted)),
                            ),
                          const SizedBox(height: 12),
                          Align(
                            alignment: Alignment.centerRight,
                            child: OutlinedButton.icon(
                              onPressed: () => _write(order),
                              icon: const Icon(Icons.rate_review_outlined, size: 18),
                              label: const Text('Beri Ulasan'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    ),
  );
}
