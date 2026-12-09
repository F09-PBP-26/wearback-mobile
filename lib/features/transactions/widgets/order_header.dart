import 'package:flutter/material.dart';
import 'package:wearback_mobile/core/widgets/wearback_top_bar.dart';

/// Header (logo, keranjang, pencarian)
class OrdersHeader extends StatefulWidget {
  const OrdersHeader({super.key, required this.onQueryChanged, this.onCart});

  final ValueChanged<String> onQueryChanged;
  final VoidCallback? onCart;

  @override
  State<OrdersHeader> createState() => _OrdersHeaderState();
}

class _OrdersHeaderState extends State<OrdersHeader> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return WearBackTopBar(
      actions: [
        OutlinedButton.icon(
          onPressed: widget.onCart,
          style: OutlinedButton.styleFrom(
            foregroundColor: WearBackTopBarPalette.primary,
            backgroundColor: WearBackTopBarPalette.searchFill,
            side: const BorderSide(color: WearBackTopBarPalette.searchBorder),
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
            textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          icon: const Icon(Icons.shopping_cart_outlined, size: 16),
          label: const Text('Keranjang'),
        ),
      ],
      searchController: _searchController,
      searchHint: 'Cari pesanan atau produk',
      onSearchChanged: (value) {
        setState(() {});
        widget.onQueryChanged(value);
      },
      onSearchSubmitted: widget.onQueryChanged,
      onSearchPressed: () => widget.onQueryChanged(_searchController.text),
      showSearchClear: _searchController.text.isNotEmpty,
      onSearchClear: () {
        _searchController.clear();
        setState(() {});
        widget.onQueryChanged('');
      },
    );
  }
}
