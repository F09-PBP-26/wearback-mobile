import 'package:flutter/material.dart';
import 'package:wearback_mobile/features/account/services/auth_session.dart';
import 'package:wearback_mobile/features/dropoff/screens/dropoff_screen.dart';
import 'package:wearback_mobile/features/reviews/screens/review_list_screen.dart';
import 'package:wearback_mobile/features/transactions/models/order.dart';
import 'package:wearback_mobile/features/transactions/models/wb_colors.dart';
import 'package:wearback_mobile/features/transactions/screens/cart_screen.dart';
import 'package:wearback_mobile/features/transactions/services/api_client_transactions.dart';
import 'package:wearback_mobile/features/transactions/widgets/filter.dart';
import 'package:wearback_mobile/features/transactions/widgets/order_card.dart';
import 'package:wearback_mobile/features/transactions/widgets/order_empty.dart';
import 'package:wearback_mobile/features/transactions/widgets/order_header.dart';

class TransactionHistoryScreen extends StatefulWidget {
  const TransactionHistoryScreen({
    super.key,
    required this.authSession,
    this.orders,
    this.onTabSelected,
    this.onOpenCart,
    this.onOrderAction,
  });

  final AuthSessionController authSession;
  final List<Order>? orders;
  final ValueChanged<int>? onTabSelected;
  final VoidCallback? onOpenCart;
  final ValueChanged<Order>? onOrderAction;

  @override
  State<TransactionHistoryScreen> createState() => _TransactionHistoryScreenState();
}

class _TransactionHistoryScreenState extends State<TransactionHistoryScreen> {
  static const _filters = ['All', 'Ongoing', 'Shipped', 'Completed', 'Cancelled'];

  late final TransactionService _transactionService;

  int _filterIndex = 0;
  String _query = '';

  late Future<List<Order>> _ordersFuture;

  @override
  void initState() {
    super.initState();
    _transactionService = TransactionService(get: widget.authSession.api.authenticatedGet);
    _ordersFuture = _loadOrders();
  }

  Future<List<Order>> _loadOrders() async {
    if (widget.orders != null) return widget.orders!;

    final session = widget.authSession;

    // Tunggu pemulihan session jika belum selesai.
    if (!session.initialized && session.isLoading) {
      while (session.isLoading) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }

    // Jika belum pernah restore, jalankan restore.
    if (!session.initialized && !session.isLoading) {
      await session.restore();
    }

    if (session.user == null) {
      throw Exception('Silakan login terlebih dahulu.');
    }

    return _transactionService.getTransactionHistory();
  }

  bool _matchesFilter(Order order) => switch (_filterIndex) {
    1 => order.status == OrderStatus.ongoing,
    2 => order.status == OrderStatus.paid || order.status == OrderStatus.delivered,
    3 => order.status == OrderStatus.completed,
    4 => order.status == OrderStatus.cancelled,
    _ => true,
  };

  // Filter transaksi
  List<Order> _visibleFor(List<Order> allOrders) {
    final q = _query.trim().toLowerCase();

    return allOrders.where((order) {
      final bySearch =
          q.isEmpty ||
          '#${order.displayNumber}'.contains(q) ||
          order.itemName.toLowerCase().contains(q) ||
          (order.sellerName ?? '').toLowerCase().contains(q);

      return _matchesFilter(order) && bySearch;
    }).toList();
  }

  /// Action Order Card.
  void _handleOrderAction(Order order) {
    if (widget.onOrderAction != null) {
      widget.onOrderAction!(order);
      return;
    }

    final Widget? target = switch (order.status) {
      OrderStatus.ongoing || OrderStatus.paid => const DropoffScreen(),
      OrderStatus.delivered || OrderStatus.completed => const ReviewListScreen(),
      OrderStatus.cancelled => null,
    };

    if (target != null) {
      Navigator.push<void>(context, MaterialPageRoute<void>(builder: (_) => target));
    }
  }

  void _retryLoad() {
    setState(() {
      _ordersFuture = _loadOrders();
    });
  }

  Future<void> _openCart() async {
    final checkedOut = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(builder: (_) => CartScreen(authSession: widget.authSession)),
    );

    if (checkedOut == true && mounted) {
      _retryLoad();
    }
  }

  @override
  void dispose() {
    _transactionService.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WBColors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            OrdersHeader(onQueryChanged: (v) => setState(() => _query = v), onCart: widget.onOpenCart ?? _openCart),
            Expanded(
              child: FutureBuilder<List<Order>>(
                future: _ordersFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (snapshot.hasError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Gagal memuat riwayat transaksi.', textAlign: TextAlign.center),
                            const SizedBox(height: 8),
                            Text('${snapshot.error}', textAlign: TextAlign.center),
                            const SizedBox(height: 16),
                            ElevatedButton(onPressed: _retryLoad, child: const Text('Coba Lagi')),
                          ],
                        ),
                      ),
                    );
                  }

                  final allOrders = snapshot.data ?? [];
                  final orders = _visibleFor(allOrders);

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    children: [
                      SizedBox(
                        height: 46,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _filters.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 10),
                          itemBuilder: (_, i) => FilterOrder(
                            label: _filters[i],
                            selected: i == _filterIndex,
                            onTap: () {
                              setState(() => _filterIndex = i);
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (orders.isEmpty)
                        const OrdersEmptyState()
                      else
                        for (final order in orders) ...[
                          OrderCard(order: order, onAction: () => _handleOrderAction(order)),
                          const SizedBox(height: 16),
                        ],
                      if (orders.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Showing ${orders.length} '
                            'purchase${orders.length != 1 ? 's' : ''}',
                            style: const TextStyle(color: WBColors.muted, fontSize: 14),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
