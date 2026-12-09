import 'package:flutter/material.dart';
import 'package:wearback_mobile/features/transactions/models/cart.dart';
import 'package:wearback_mobile/features/transactions/models/wb_colors.dart';
import 'package:wearback_mobile/features/transactions/services/api_client_carts.dart';
import 'package:wearback_mobile/features/transactions/services/api_client_transactions.dart';
import 'package:wearback_mobile/features/transactions/services/carts_service.dart';
import 'package:wearback_mobile/features/transactions/widgets/cart_buy.dart';
import 'package:wearback_mobile/features/transactions/widgets/cart_card.dart';
import 'package:wearback_mobile/features/transactions/widgets/cart_empty.dart';
import 'package:wearback_mobile/features/transactions/widgets/cart_header.dart';
import 'package:wearback_mobile/features/transactions/widgets/cart_remove_component.dart';
import 'package:wearback_mobile/features/transactions/widgets/cart_select.dart';
import 'package:wearback_mobile/features/transactions/widgets/cart_summary.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key, this.controller, this.apiClient, this.onCheckoutSuccess});

  final CartController? controller;
  final CartApiClient? apiClient;
  final void Function(BuildContext context)? onCheckoutSuccess;

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  late final CartController _c;
  late final bool _ownsController;
  late final bool _ownsApiClient;
  bool _buying = false;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _ownsApiClient = widget.controller == null && widget.apiClient == null;
    _c = widget.controller ?? CartController(apiClient: widget.apiClient ?? CartApiClient());

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _c.load();
    });
  }

  @override
  void dispose() {
    if (_ownsApiClient) {
      _c.apiClient.close();
    }
    if (_ownsController) {
      _c.dispose();
    }
    super.dispose();
  }

  String _errorMessage(Object error) {
    if (error is TransactionApiException) return error.message;
    return 'Terjadi kesalahan. Silakan coba lagi.';
  }

  Future<void> _runAction(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (mounted) _toast(_errorMessage(e));
    }
  }

  Future<void> _buy() async {
    setState(() => _buying = true);

    try {
      await _c.checkout();

      if (!mounted) return;

      if (widget.onCheckoutSuccess != null) {
        widget.onCheckoutSuccess!(context);
      } else {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (!mounted) return;
      _toast(_errorMessage(e));
    } finally {
      if (mounted) setState(() => _buying = false);
    }
  }

  Future<void> _confirmRemove(CartItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => CartRemoveDialog(itemName: item.name),
    );

    if (ok != true) return;
    await _runAction(() => _c.remove(item.id));
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: WBColors.bg,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                CartTopBar(productCount: _c.productCount),
                Expanded(child: _body()),
                if (_c.items.isNotEmpty)
                  CartBuyBar(
                    total: _c.total,
                    quantity: _c.selectedQuantity,
                    enabled: _c.hasSelection && !_buying,
                    loading: _buying,
                    onBuy: _buy,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _body() {
    if (_c.loading && _c.items.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: WBColors.primary));
    }

    if (_c.error != null && _c.items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_c.error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _c.load,
                style: FilledButton.styleFrom(backgroundColor: WBColors.primary),
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    if (_c.items.isEmpty) {
      return const CartEmpty();
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
      children: [
        const Text(
          'Keranjang kamu',
          style: TextStyle(fontFamily: 'serif', fontSize: 38, height: 1.1, color: WBColors.primary),
        ),
        const SizedBox(height: 20),
        CartSelectAllRow(
          state: _c.selectAllState,
          selectedCount: _c.selectedProducts,
          total: _c.productCount,
          onTap: () => _runAction(_c.toggleSelectAll),
        ),
        const SizedBox(height: 14),
        for (final item in _c.items) ...[
          CartItemCard(
            item: item,
            onToggle: () => _runAction(() => _c.toggleSelected(item.id)),
            onRemove: () => _confirmRemove(item),
            onIncrease: item.canIncrease ? () => _runAction(() => _c.increase(item.id)) : null,
            onDecrease: item.canDecrease ? () => _runAction(() => _c.decrease(item.id)) : null,
          ),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 4),
        CartOrderSummary(selectedQuantity: _c.selectedQuantity, subtotal: _c.subtotal, total: _c.total),
      ],
    );
  }
}
