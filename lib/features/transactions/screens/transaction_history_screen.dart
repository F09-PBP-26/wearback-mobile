import 'package:flutter/material.dart';
import 'package:wearback_mobile/features/transactions/models/format.dart';
import 'package:wearback_mobile/features/transactions/models/order.dart';
import 'package:wearback_mobile/features/transactions/models/wb_colors.dart';
import 'package:wearback_mobile/features/transactions/screens/cart_screen.dart';
import 'package:wearback_mobile/features/transactions/services/api_client_carts.dart';
import 'package:wearback_mobile/features/transactions/services/api_client_transactions.dart';
import 'package:wearback_mobile/features/transactions/widgets/filter.dart';
import 'package:wearback_mobile/features/transactions/widgets/order_card.dart';
import 'package:wearback_mobile/features/transactions/widgets/order_empty.dart';
import 'package:wearback_mobile/features/transactions/widgets/order_header.dart';
import 'package:wearback_mobile/features/transactions/widgets/order_status.dart';

class TransactionHistoryScreen extends StatefulWidget {
  const TransactionHistoryScreen({
    super.key,
    this.orders,
    this.service,
    this.cartClient,
    this.authenticated = true,
    this.refreshVersion = 0,
    this.onAuthenticate,
    this.onAuthenticationExpired,
    this.onOpenCart,
    this.onOrderAction,
    this.onOpenDropoff,
    this.onOpenReviews,
  });

  final List<Order>? orders;
  final TransactionService? service;
  final CartApiClient? cartClient;
  final bool authenticated;
  final int refreshVersion;
  final Future<bool> Function()? onAuthenticate;
  final Future<void> Function()? onAuthenticationExpired;
  final VoidCallback? onOpenCart;
  final ValueChanged<Order>? onOrderAction;
  final VoidCallback? onOpenDropoff;
  final VoidCallback? onOpenReviews;

  @override
  State<TransactionHistoryScreen> createState() => _TransactionHistoryScreenState();
}

class _TransactionHistoryScreenState extends State<TransactionHistoryScreen> {
  static const _filters = ['Semua', 'Berlangsung', 'Menunggu penjual', 'Dikirim', 'Selesai', 'Dibatalkan'];

  late final TransactionService _transactionService;
  late final bool _ownsService;

  int _filterIndex = 0;
  String _query = '';

  late Future<List<Order>> _ordersFuture;

  @override
  void initState() {
    super.initState();
    _ownsService = widget.service == null;
    _transactionService = widget.service ?? TransactionService();
    _ordersFuture = _loadOrders();
  }

  @override
  void didUpdateWidget(covariant TransactionHistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.authenticated != widget.authenticated ||
        oldWidget.orders != widget.orders ||
        oldWidget.refreshVersion != widget.refreshVersion) {
      _ordersFuture = _loadOrders();
    }
  }

  Future<List<Order>> _loadOrders() async {
    if (widget.orders != null) {
      return widget.orders!;
    }
    if (!widget.authenticated) {
      return const [];
    }
    try {
      return await _transactionService.getTransactionHistory();
    } on TransactionApiException catch (error) {
      if (error.isAuthError) {
        await widget.onAuthenticationExpired?.call();
      }
      rethrow;
    }
  }

  bool _matchesFilter(Order order) => switch (_filterIndex) {
    1 => order.status == OrderStatus.ongoing,
    2 => order.status == OrderStatus.paid,
    3 => order.status == OrderStatus.delivered,
    4 => order.status == OrderStatus.completed,
    5 => order.status == OrderStatus.cancelled,
    _ => true,
  };

  List<Order> _visibleFor(List<Order> allOrders) {
    final q = _query.trim().toLowerCase();

    return allOrders.where((order) {
      final bySearch =
          q.isEmpty ||
          '#${order.displayNumber}'.toLowerCase().contains(q) ||
          order.itemName.toLowerCase().contains(q) ||
          (order.sellerName ?? '').toLowerCase().contains(q);

      return _matchesFilter(order) && bySearch;
    }).toList();
  }

  void _handleOrderAction(Order order) {
    if (widget.onOrderAction != null) {
      widget.onOrderAction!(order);
      return;
    }

    switch (order.status) {
      case OrderStatus.ongoing:
      case OrderStatus.paid:
      case OrderStatus.delivered:
        _showOrderDetailSheet(order);
      case OrderStatus.completed:
        widget.onOpenReviews?.call();
      case OrderStatus.cancelled:
        break;
    }
  }

  void _showOrderDetailSheet(Order order) {
    var isPaying = false;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Pesanan #${order.displayNumber}',
                        style: const TextStyle(color: WBColors.primary, fontWeight: FontWeight.w700, fontSize: 18),
                      ),
                    ),
                    OrderStatusBadge(status: order.status),
                  ],
                ),
                const SizedBox(height: 6),
                Text(formatDateLong(order.createdAt), style: const TextStyle(color: WBColors.muted, fontSize: 13)),
                const Divider(height: 24, color: WBColors.border),
                Text(
                  order.displayTitle,
                  style: const TextStyle(color: WBColors.primary, fontWeight: FontWeight.w700, fontSize: 16),
                ),
                const SizedBox(height: 6),
                Text(
                  [
                    '${order.itemCount} item',
                    if (order.sellerName != null && order.sellerName!.isNotEmpty) 'Penjual: ${order.sellerName}',
                  ].join(' · '),
                  style: const TextStyle(color: WBColors.muted, fontSize: 13),
                ),
                const SizedBox(height: 8),
                Text(
                  'Total: ${formatRupiah(order.price)}',
                  style: const TextStyle(color: WBColors.primary, fontWeight: FontWeight.w700, fontSize: 16),
                ),
                if (order.dropoffLocation != null && order.dropoffLocation!.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Lokasi drop-off: ${order.dropoffLocation}',
                    style: const TextStyle(color: WBColors.primary, fontSize: 13),
                  ),
                ],
                if (order.statusMessage != null && order.statusMessage!.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(order.statusMessage!, style: const TextStyle(color: WBColors.muted, fontSize: 13)),
                ],
                const SizedBox(height: 16),
                if (order.status == OrderStatus.ongoing) ...[
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: isPaying
                          ? null
                          : () async {
                              setSheetState(() => isPaying = true);
                              try {
                                await _transactionService.instaPayOrder(order);
                                if (sheetContext.mounted) Navigator.pop(sheetContext);
                                if (!mounted) return;
                                _retryLoad();
                                ScaffoldMessenger.of(context)
                                  ..removeCurrentSnackBar()
                                  ..showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Pembayaran demo berhasil! Pesanan #${order.displayNumber} sudah dibayar.',
                                      ),
                                    ),
                                  );
                              } on TransactionApiException catch (error) {
                                if (sheetContext.mounted) setSheetState(() => isPaying = false);
                                if (!mounted) return;
                                if (error.isAuthError) {
                                  await widget.onAuthenticationExpired?.call();
                                  if (!mounted) return;
                                }
                                ScaffoldMessenger.of(context)
                                  ..removeCurrentSnackBar()
                                  ..showSnackBar(SnackBar(content: Text(error.message)));
                              }
                            },
                      style: FilledButton.styleFrom(backgroundColor: WBColors.primary),
                      icon: isPaying
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.flash_on_outlined),
                      label: Text(isPaying ? 'Memproses pembayaran...' : 'Insta Bayar (Demo)'),
                    ),
                  ),
                  if (widget.onOpenDropoff != null) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: isPaying
                            ? null
                            : () {
                                Navigator.pop(sheetContext);
                                widget.onOpenDropoff?.call();
                              },
                        icon: const Icon(Icons.location_on_outlined),
                        label: const Text('Pilih Lokasi Drop-off'),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                ],
                SizedBox(
                  width: double.infinity,
                  child: order.status == OrderStatus.ongoing
                      ? TextButton(
                          onPressed: isPaying ? null : () => Navigator.pop(sheetContext),
                          child: const Text('Tutup'),
                        )
                      : FilledButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          style: FilledButton.styleFrom(backgroundColor: WBColors.primary),
                          child: const Text('Tutup'),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _retryLoad() {
    setState(() {
      _ordersFuture = _loadOrders();
    });
  }

  Future<void> _openLogin() async {
    final loggedIn = await widget.onAuthenticate?.call();
    if (loggedIn == true && mounted) {
      _retryLoad();
    }
  }

  Future<void> _openCart() async {
    if (!widget.authenticated && widget.orders == null) {
      final loggedIn = await widget.onAuthenticate?.call();
      if (loggedIn != true || !mounted) return;
      _retryLoad();
    }
    if (!mounted) return;
    final checkedOut = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => CartScreen(
          apiClient: widget.cartClient,
          onAuthenticate: widget.onAuthenticate,
          onAuthenticationExpired: widget.onAuthenticationExpired,
        ),
      ),
    );
    if (checkedOut == true && mounted) _retryLoad();
  }

  @override
  void dispose() {
    if (_ownsService) {
      _transactionService.close();
    }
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
            Expanded(child: _buildContent()),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    if (!widget.authenticated && widget.orders == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline, size: 48, color: WBColors.muted),
              const SizedBox(height: 12),
              const Text(
                'Masuk untuk melihat riwayat transaksi kamu.',
                textAlign: TextAlign.center,
                style: TextStyle(color: WBColors.primary, fontSize: 16, fontWeight: FontWeight.w600),
              ),
              if (widget.onAuthenticate != null) ...[
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _openLogin,
                  style: FilledButton.styleFrom(backgroundColor: WBColors.primary),
                  child: const Text('Masuk'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return FutureBuilder<List<Order>>(
      future: _ordersFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: WBColors.primary));
        }

        if (snapshot.hasError) {
          final error = snapshot.error;
          final isAuthError = error is TransactionApiException && error.isAuthError;
          final message = error is TransactionApiException
              ? error.message
              : 'Gagal memuat riwayat transaksi. Silakan coba lagi.';
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(message, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  if (isAuthError && widget.onAuthenticate != null) ...[
                    FilledButton(
                      onPressed: _openLogin,
                      style: FilledButton.styleFrom(backgroundColor: WBColors.primary),
                      child: const Text('Masuk'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(onPressed: _retryLoad, child: const Text('Coba Lagi')),
                  ] else
                    FilledButton(
                      onPressed: _retryLoad,
                      style: FilledButton.styleFrom(backgroundColor: WBColors.primary),
                      child: const Text('Coba Lagi'),
                    ),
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
                  'Menampilkan ${orders.length} pesanan',
                  style: const TextStyle(color: WBColors.muted, fontSize: 14),
                ),
              ),
          ],
        );
      },
    );
  }
}
