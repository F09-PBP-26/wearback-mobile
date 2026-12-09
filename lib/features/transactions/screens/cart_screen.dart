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
  const CartScreen({
    super.key,
    this.controller,
    this.apiClient,
    this.onCheckoutSuccess,
    this.onAuthenticate,
    this.onAuthenticationExpired,
  });

  final CartController? controller;
  final CartApiClient? apiClient;
  final void Function(BuildContext context)? onCheckoutSuccess;
  final Future<bool> Function()? onAuthenticate;
  final Future<void> Function()? onAuthenticationExpired;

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
      if (mounted) _loadCart();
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

  Future<void> _loadCart() async {
    await _c.load();
    if (!mounted) return;
    if (_c.hasAuthError) {
      await widget.onAuthenticationExpired?.call();
    }
  }

  Future<void> _handleLogin() async {
    final authenticate = widget.onAuthenticate;
    if (authenticate == null) return;
    final signedIn = await authenticate();
    if (signedIn && mounted) {
      await _loadCart();
    }
  }

  Future<void> _handleError(Object error) async {
    if (error is TransactionApiException && error.isAuthError) {
      await widget.onAuthenticationExpired?.call();
      _c.clear();
      if (!mounted) return;
      _toast(
        error.message,
        action: widget.onAuthenticate != null ? SnackBarAction(label: 'Masuk', onPressed: _handleLogin) : null,
      );
      return;
    }
    if (mounted) _toast(_errorMessage(error));
  }

  Future<void> _runAction(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      await _handleError(e);
    }
  }

  Future<void> _buy() async {
    if (_buying || _c.mutating) return;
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
      await _handleError(e);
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

  void _toast(String msg, {SnackBarAction? action}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), action: action));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final busy = _buying || _c.mutating;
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
                    enabled: _c.hasSelection && !busy,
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
              if (_c.hasAuthError && widget.onAuthenticate != null) ...[
                FilledButton(
                  onPressed: _handleLogin,
                  style: FilledButton.styleFrom(backgroundColor: WBColors.primary),
                  child: const Text('Masuk'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(onPressed: _loadCart, child: const Text('Coba Lagi')),
              ] else
                FilledButton(
                  onPressed: _loadCart,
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

    final globalBusy = _buying || _c.mutating;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
      children: [
        if (_c.error != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.errorContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(child: Text(_c.error!, style: const TextStyle(fontSize: 13))),
                TextButton(onPressed: _c.loading ? null : _loadCart, child: const Text('Coba Lagi')),
              ],
            ),
          ),
        ],
        const Text(
          'Keranjang kamu',
          style: TextStyle(fontFamily: 'serif', fontSize: 38, height: 1.1, color: WBColors.primary),
        ),
        const SizedBox(height: 20),
        CartSelectAllRow(
          state: _c.selectAllState,
          selectedCount: _c.selectedProducts,
          total: _c.productCount,
          onTap: globalBusy ? null : () => _runAction(_c.toggleSelectAll),
        ),
        const SizedBox(height: 14),
        for (final item in _c.items) ...[
          CartItemCard(
            item: item,
            onToggle: (globalBusy || _c.isItemBusy(item.id))
                ? null
                : () => _runAction(() => _c.toggleSelected(item.id)),
            onRemove: (globalBusy || _c.isItemBusy(item.id)) ? null : () => _confirmRemove(item),
            onIncrease: (globalBusy || _c.isItemBusy(item.id) || !item.canIncrease)
                ? null
                : () => _runAction(() => _c.increase(item.id)),
            onDecrease: (globalBusy || _c.isItemBusy(item.id) || !item.canDecrease)
                ? null
                : () => _runAction(() => _c.decrease(item.id)),
          ),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 4),
        CartOrderSummary(selectedQuantity: _c.selectedQuantity, subtotal: _c.subtotal, total: _c.total),
      ],
    );
  }
}
