import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wearback_mobile/features/account/services/auth_session.dart';

import 'package:wearback_mobile/features/transactions/models/cart.dart';
import 'package:wearback_mobile/features/transactions/models/wb_colors.dart';
import 'package:wearback_mobile/features/transactions/screens/transaction_history_screen.dart';
import 'package:wearback_mobile/features/transactions/services/api_client_carts.dart';
import 'package:wearback_mobile/features/transactions/services/carts_service.dart';
import 'package:wearback_mobile/features/transactions/widgets/cart_buy.dart';
import 'package:wearback_mobile/features/transactions/widgets/cart_card.dart';
import 'package:wearback_mobile/features/transactions/widgets/cart_empty.dart';
import 'package:wearback_mobile/features/transactions/widgets/cart_header.dart';
import 'package:wearback_mobile/features/transactions/widgets/cart_remove_component.dart';
import 'package:wearback_mobile/features/transactions/widgets/cart_select.dart';
import 'package:wearback_mobile/features/transactions/widgets/cart_summary.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key, this.controller, this.authSession, this.onCheckoutSuccess});

  final CartController? controller;
  final AuthSessionController? authSession;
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

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeCart();
    });
  }

  Future<void> _initializeCart() async {
    // Jika controller diberikan dari luar, gunakan controller tersebut.
    if (widget.controller != null) {
      _c = widget.controller;

      if (mounted) setState(() {});
      await _c!.load();
      return;
    }

    final session = widget.authSession;

    if (session == null) {
      if (mounted) {
        setState(() {
          _authError = 'Session autentikasi tidak tersedia.';
        });
      }
      return;
    }

    // Tunggu jika pemulihan session sedang berlangsung.
    while (mounted && session.isLoading) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }

    if (!mounted) return;

    // Pulihkan session jika belum pernah diinisialisasi.
    if (!session.initialized) {
      await session.restore();
    }

    if (!mounted) return;

    if (session.user == null) {
      setState(() {
        _authError = session.restoreError ?? 'Silakan login terlebih dahulu untuk melihat cart.';
      });
      return;
    }

    // Gunakan sessionHeaders dari AuthSessionController.
    final apiClient = CartApiClient(headersProvider: session.sessionHeaders);

    _c = CartController(apiClient: apiClient);

    _ownsController = true;

    setState(() {});

    await _c!.load();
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

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Checkout berhasil!'),
        ),
      );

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
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    if (_authError != null) {
      return Scaffold(
        backgroundColor: WBColors.bg,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(_authError!, textAlign: TextAlign.center),
          ),
        ),
      );
    }

    final controller = _c;

    if (controller == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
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
      return const Center(child: CircularProgressIndicator(color: WBColors.primary));
    }

    if (controller.error != null && controller.items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(controller.error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: controller.load,
                style: FilledButton.styleFrom(backgroundColor: WBColors.primary),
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
        Text('Your cart', style: GoogleFonts.instrumentSerif(fontSize: 48, height: 1.1, color: WBColors.primary)),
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
            onIncrease: item.canIncrease ? () => controller.increase(item.id) : null,
            onDecrease: item.canDecrease ? () => controller.decrease(item.id) : null,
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
