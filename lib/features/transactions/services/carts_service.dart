import 'package:flutter/foundation.dart';
import 'package:wearback_mobile/features/transactions/models/cart.dart';
import 'package:wearback_mobile/features/transactions/services/api_client_carts.dart';
import 'package:wearback_mobile/features/transactions/services/api_client_transactions.dart';

class CartController extends ChangeNotifier {
  CartController({required this.apiClient});

  final CartApiClient apiClient;

  List<CartItem> _items = [];
  bool _loading = false;
  bool _disposed = false;
  String? _error;

  List<CartItem> get items => List.unmodifiable(_items);
  bool get loading => _loading;
  String? get error => _error;

  int get productCount => _items.length;

  int get selectedProducts => _items.where((item) => item.selected).length;

  int get selectedQuantity => _items.where((item) => item.selected).fold(0, (sum, item) => sum + item.quantity);

  int get subtotal => _items.where((item) => item.selected).fold(0, (sum, item) => sum + item.total);

  int get total => subtotal;

  bool get hasSelection => selectedQuantity > 0;

  bool? get selectAllState {
    if (_items.isEmpty || selectedProducts == 0) return false;
    return selectedProducts == _items.length ? true : null;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    _loading = true;
    _error = null;
    _notify();

    try {
      _items = await apiClient.fetchCart();
    } on TransactionApiException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Gagal memuat keranjang. Silakan coba lagi.';
    } finally {
      _loading = false;
      _notify();
    }
  }

  Future<void> add(int listingId, {int quantity = 1}) async {
    await apiClient.addToCart(listingId: listingId, quantity: quantity);
    await load();
  }

  Future<void> toggleSelected(int cartId) async {
    final item = _items.firstWhere((item) => item.id == cartId);
    final updatedItem = await apiClient.updateItem(cartId: cartId, selected: !item.selected);
    _replaceItem(updatedItem);
  }

  Future<void> increase(int cartId) async {
    final item = _items.firstWhere((item) => item.id == cartId);
    if (!item.canIncrease) return;
    final updatedItem = await apiClient.updateItem(cartId: cartId, quantity: item.quantity + 1);
    _replaceItem(updatedItem);
  }

  Future<void> decrease(int cartId) async {
    final item = _items.firstWhere((item) => item.id == cartId);
    if (!item.canDecrease) return;
    final updatedItem = await apiClient.updateItem(cartId: cartId, quantity: item.quantity - 1);
    _replaceItem(updatedItem);
  }

  void _replaceItem(CartItem updatedItem) {
    _items = [for (final item in _items) item.id == updatedItem.id ? updatedItem : item];
    _notify();
  }

  Future<void> remove(int cartId) async {
    await apiClient.removeItem(cartId: cartId);
    _items = _items.where((item) => item.id != cartId).toList();
    _notify();
  }

  Future<void> checkout() async {
    final selectedItems = _items.where((item) => item.selected).toList();
    if (selectedItems.isEmpty) {
      throw const TransactionApiException('Pilih minimal satu produk terlebih dahulu.');
    }

    await apiClient.checkout(cartItemIds: selectedItems.map((item) => item.id).toList());
    await load();
  }

  Future<void> toggleSelectAll() async {
    if (_items.isEmpty) return;
    final selectAll = selectAllState != true;
    final targets = _items.where((item) => item.selected != selectAll).toList();
    if (targets.isEmpty) return;

    await Future.wait(targets.map((item) => apiClient.updateItem(cartId: item.id, selected: selectAll)));
    await load();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
