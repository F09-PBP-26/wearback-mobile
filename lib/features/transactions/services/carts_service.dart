
import 'package:flutter/foundation.dart';

import '../models/cart.dart';
import '../services/api_client_carts.dart';

class CartController extends ChangeNotifier {
  CartController({
    required this.apiClient,
    required this.token,
  });

  final CartApiClient apiClient;
  final String token;

  List<CartItem> _items = [];
  bool _loading = false;
  String? _error;

  List<CartItem> get items => List.unmodifiable(_items);
  bool get loading => _loading;
  String? get error => _error;

  // Perhitungan cart
  int get productCount => _items.length;

  int get selectedProducts =>
      _items.where((item) => item.selected).length;

  int get selectedQuantity => _items
      .where((item) => item.selected)
      .fold(0, (sum, item) => sum + item.quantity);

  int get subtotal => _items
      .where((item) => item.selected)
      .fold(0, (sum, item) => sum + item.total);

  int get total => subtotal;

  bool get hasSelection => selectedQuantity > 0;

  bool? get selectAllState {
    if (_items.isEmpty || selectedProducts == 0) return false;
    return selectedProducts == _items.length ? true : null;
  }

  // Mengambil cart dari backend
  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      _items = await apiClient.fetchCart(token: token);
    } catch (e) {
      _error = e.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  // Menambahkan produk ke cart
  Future<void> add(int listingId) async {
    await apiClient.addToCart(
      token: token,
      listingId: listingId,
    );

    await load();
  }

  // Mengubah seleksi produk
  Future<void> toggleSelected(int cartId) async {
    final item = _items.firstWhere((item) => item.id == cartId);

    final updatedItem = await apiClient.updateItem(
      token: token,
      cartId: cartId,
      selected: !item.selected,
    );

    _replaceItem(updatedItem);
  }

  // Menambah quantity
  Future<void> increase(int cartId) async {
    final item = _items.firstWhere((item) => item.id == cartId);

    if (!item.canIncrease) return;

    final updatedItem = await apiClient.updateItem(
      token: token,
      cartId: cartId,
      quantity: item.quantity + 1,
    );

    _replaceItem(updatedItem);
  }

  // Mengurangi quantity
  Future<void> decrease(int cartId) async {
    final item = _items.firstWhere((item) => item.id == cartId);

    if (!item.canDecrease) return;

    final updatedItem = await apiClient.updateItem(
      token: token,
      cartId: cartId,
      quantity: item.quantity - 1,
    );

    _replaceItem(updatedItem);
  }

  // Memperbarui item berdasarkan respons backend
  void _replaceItem(CartItem updatedItem) {
    _items = [
      for (final item in _items)
        item.id == updatedItem.id ? updatedItem : item,
    ];

    notifyListeners();
  }

  // Menghapus produk dari cart
  Future<void> remove(int cartId) async {
    await apiClient.removeItem(
      token: token,
      cartId: cartId,
    );

    _items = _items.where((item) => item.id != cartId).toList();
    notifyListeners();
  }

  // Checkout produk yang dipilih
  Future<void> checkout() async {
    final selectedItems = _items.where((item) => item.selected).toList();

    if (selectedItems.isEmpty) {
      throw Exception('Select at least one item.');
    }

    await apiClient.checkout(
      token: token,
      cartItemIds: selectedItems.map((item) => item.id).toList(),
    );

    await load();
  }

  // Memilih atau membatalkan semua produk
  Future<void> toggleSelectAll() async {
    final selectAll = selectAllState != true;

    await Future.wait(
      _items.map(
        (item) => apiClient.updateItem(
          token: token,
          cartId: item.id,
          selected: selectAll,
        ),
      ),
    );

    await load();
  }
}
