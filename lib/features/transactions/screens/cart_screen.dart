
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:wearback_mobile/auth/auth_state.dart';

import '../models/cart.dart';
import '../models/wb_colors.dart';
import '../services/api_client_carts.dart';
import '../services/carts_service.dart';
import '../widgets/cart_buy.dart';
import '../widgets/cart_card.dart';
import '../widgets/cart_empty.dart';
import '../widgets/cart_header.dart';
import '../widgets/cart_remove_component.dart';
import '../widgets/cart_select.dart';
import '../widgets/cart_summary.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({
    super.key,
    this.controller,
    this.onCheckoutSuccess,
  });

  final CartController? controller;
  final void Function(BuildContext context)? onCheckoutSuccess;

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  CartController? _c;
  bool _ownsController = false;
  bool _initialized = false;
  bool _buying = false;
  String? _authError;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (_initialized) return;
    _initialized = true;

    if (widget.controller != null) {
      _c = widget.controller;
    } else {
      final token = context.read<AuthState>().token;

      if (token == null || token.isEmpty) {
        _authError = 'Silakan login terlebih dahulu untuk melihat cart.';
        return;
      }

      _c = CartController(
        apiClient: CartApiClient(),
        token: token,
      );

      _ownsController = true;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _c?.load();
    });
  }

  @override
  void dispose() {
    if (_ownsController && _c != null) {
      _c!.apiClient.close();
      _c!.dispose();
    }

    super.dispose();
  }

  Future<void> _buy() async {
    final controller = _c!;
    setState(() => _buying = true);

    try {
      await controller.checkout();

      if (!mounted) return;

      if (widget.onCheckoutSuccess != null) {
        widget.onCheckoutSuccess!(context);
      } else {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (!mounted) return;
      _toast(e.toString().replaceFirst('Exception: ', ''));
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

    try {
      await _c!.remove(item.id);
    } catch (e) {
      if (mounted) {
        _toast(e.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_authError != null) {
      return Scaffold(
        backgroundColor: WBColors.bg,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              _authError!,
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final controller = _c;

    if (controller == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: WBColors.bg,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                CartTopBar(productCount: controller.productCount),
                Expanded(child: _body()),
                if (controller.items.isNotEmpty)
                  CartBuyBar(
                    total: controller.total,
                    quantity: controller.selectedQuantity,
                    enabled: controller.hasSelection && !_buying,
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
    final controller = _c!;

    if (controller.loading && controller.items.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: WBColors.primary),
      );
    }

    if (controller.error != null && controller.items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                controller.error!,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: controller.load,
                style: FilledButton.styleFrom(
                  backgroundColor: WBColors.primary,
                ),
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }

    if (controller.items.isEmpty) {
      return const CartEmpty();
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
      children: [
        Text(
          'Your cart',
          style: GoogleFonts.instrumentSerif(
            fontSize: 48,
            height: 1.1,
            color: WBColors.primary,
          ),
        ),
        const SizedBox(height: 20),
        CartSelectAllRow(
          state: controller.selectAllState,
          selectedCount: controller.selectedProducts,
          total: controller.productCount,
          onTap: controller.toggleSelectAll,
        ),
        const SizedBox(height: 14),
        for (final item in controller.items) ...[
          CartItemCard(
            item: item,
            onToggle: () => controller.toggleSelected(item.id),
            onRemove: () => _confirmRemove(item),
            onIncrease:
                item.canIncrease ? () => controller.increase(item.id) : null,
            onDecrease:
                item.canDecrease ? () => controller.decrease(item.id) : null,
          ),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 4),
        CartOrderSummary(
          selectedQuantity: controller.selectedQuantity,
          subtotal: controller.subtotal,
          total: controller.total,
        ),
      ],
    );
  }
}
