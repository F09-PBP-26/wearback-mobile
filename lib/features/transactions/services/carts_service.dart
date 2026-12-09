import 'package:flutter/foundation.dart';
import 'package:wearback_mobile/features/transactions/models/cart.dart';
import 'package:wearback_mobile/features/transactions/services/api_client_carts.dart';
import 'package:wearback_mobile/features/transactions/services/api_client_transactions.dart';

class CartController extends ChangeNotifier {
  CartController({required this.apiClient});

  final CartApiClient apiClient;

  List<CartItem> _items = [];
  bool _loading = false;
  bool _mutating = false;
  bool _disposed = false;
  bool _authError = false;
  final Set<int> _busyItemIds = <int>{};
  int _loadRequest = 0;
  String? _error;

  List<CartItem> get items => List.unmodifiable(_items);
  bool get loading => _loading;
  bool get mutating => _mutating;
  bool get hasAuthError => _authError;
  String? get error => _error;
  bool isItemBusy(int cartId) => _busyItemIds.contains(cartId);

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

  void clear() {
    _loadRequest++;
    _items = [];
    _error = null;
    _authError = false;
    _loading = false;
    _mutating = false;
    _busyItemIds.clear();
    _notify();
  }

  Future<void> load() async {
    final request = ++_loadRequest;
    _loading = true;
    _error = null;
    _authError = false;
    _notify();

    try {
      final fetched = await apiClient.fetchCart();
      if (request != _loadRequest) return;
      _items = fetched;
    } on TransactionApiException catch (e) {
      if (request != _loadRequest) return;
      _error = e.message;
      _authError = e.isAuthError;
      if (e.isAuthError) _items = [];
    } catch (_) {
      if (request != _loadRequest) return;
      _error = 'Gagal memuat keranjang. Silakan coba lagi.';
    } finally {
      if (request == _loadRequest) {
        _loading = false;
        _notify();
      }
    }
  }

  Future<void> add(int listingId, {int quantity = 1}) async {
    await apiClient.addToCart(listingId: listingId, quantity: quantity);
    await load();
  }

  Future<void> toggleSelected(int cartId) async {
    if (_mutating || _busyItemIds.contains(cartId)) return;
    final index = _items.indexWhere((item) => item.id == cartId);
    if (index == -1) return;
    final item = _items[index];
    _busyItemIds.add(cartId);
    _notify();
    try {
      final updatedItem = await apiClient.updateItem(cartId: cartId, selected: !item.selected);
      _replaceItem(updatedItem);
    } finally {
      _busyItemIds.remove(cartId);
      _notify();
    }
  }

  Future<void> increase(int cartId) async {
    if (_mutating || _busyItemIds.contains(cartId)) return;
    final index = _items.indexWhere((item) => item.id == cartId);
    if (index == -1) return;
    final item = _items[index];
    if (!item.canIncrease) return;
    _busyItemIds.add(cartId);
    _notify();
    try {
      final updatedItem = await apiClient.updateItem(cartId: cartId, quantity: item.quantity + 1);
      _replaceItem(updatedItem);
    } finally {
      _busyItemIds.remove(cartId);
      _notify();
    }
  }

  Future<void> decrease(int cartId) async {
    if (_mutating || _busyItemIds.contains(cartId)) return;
    final index = _items.indexWhere((item) => item.id == cartId);
    if (index == -1) return;
    final item = _items[index];
    if (!item.canDecrease) return;
    _busyItemIds.add(cartId);
    _notify();
    try {
      final updatedItem = await apiClient.updateItem(cartId: cartId, quantity: item.quantity - 1);
      _replaceItem(updatedItem);
    } finally {
      _busyItemIds.remove(cartId);
      _notify();
    }
  }

  void _replaceItem(CartItem updatedItem) {
    _items = [for (final item in _items) item.id == updatedItem.id ? updatedItem : item];
    _notify();
  }

  Future<void> remove(int cartId) async {
    if (_mutating || _busyItemIds.contains(cartId)) return;
    final index = _items.indexWhere((item) => item.id == cartId);
    if (index == -1) return;
    _busyItemIds.add(cartId);
    _notify();
    try {
      await apiClient.removeItem(cartId: cartId);
      _items = _items.where((item) => item.id != cartId).toList();
    } finally {
      _busyItemIds.remove(cartId);
      _notify();
    }
  }

  Future<void> checkout() async {
    if (_mutating) return;
    final selectedItems = _items.where((item) => item.selected).toList();
    if (selectedItems.isEmpty) {
      throw const TransactionApiException('Pilih minimal satu produk terlebih dahulu.');
    }

    _mutating = true;
    _notify();
    try {
      await apiClient.checkout(cartItemIds: selectedItems.map((item) => item.id).toList());
    } finally {
      _mutating = false;
      _notify();
    }
    await load();
  }

  Future<void> toggleSelectAll() async {
    if (_items.isEmpty || _mutating) return;
    final selectAll = selectAllState != true;
    final targets = _items.where((item) => item.selected != selectAll).toList();
    if (targets.isEmpty) return;

    _mutating = true;
    _notify();
    try {
      await Future.wait(targets.map((item) => apiClient.updateItem(cartId: item.id, selected: selectAll)));
    } finally {
      _mutating = false;
      await load();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
