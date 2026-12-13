import 'dart:async';

import '../models/price_list_model.dart';
import '../utils/cart_provider.dart';
import '../utils/user_session.dart';
import 'api_service.dart';

/// Keeps the customer's cart saved on the server, so the staff can see what the
/// customer put in the cart and the cart survives closing the app.
///
/// - [start] restores the saved cart, then saves every change (debounced).
/// - [stop] is called on logout: it stops saving and empties the local cart only.
class CartSyncService {
  CartSyncService._internal();
  static final CartSyncService instance = CartSyncService._internal();

  static const Duration _debounce = Duration(milliseconds: 1200);

  final ApiService _api = ApiService();
  final CartProvider _cart = CartProvider.instance;

  bool _active = false;
  bool _restoring = false;
  bool _listening = false;
  bool _syncing = false;
  bool _pending = false;
  Timer? _timer;

  bool get _isCustomer {
    final type = UserSession.instance.userType;
    return type == 'CUSTOMER' || type == 'CUSTOMER_EMP';
  }

  /// Restores the cart saved on the server and starts saving changes.
  Future<void> start() async {
    if (!_isCustomer || _active) return;
    _active = true;
    if (!_listening) {
      _cart.addListener(_onCartChanged);
      _listening = true;
    }

    _restoring = true;
    try {
      final result = await _api.getMyCart();
      if (result['success'] == true) {
        final entries = <CartEntry>[];
        for (final raw in (result['items'] as List? ?? [])) {
          final m = Map<String, dynamic>.from(raw as Map);
          final int priceListId = _toInt(m['priceListId']);
          final int itemId = _toInt(m['itemId']);
          final int qty = _toInt(m['qty']);
          if (priceListId == 0 || itemId == 0 || qty <= 0) continue;
          entries.add(CartEntry(
            priceListId: priceListId,
            priceListName: (m['priceListName'] ?? 'كشف #$priceListId').toString(),
            item: PriceListItemModel(
              id: itemId,
              itemCode: (m['itemCode'] ?? '').toString(),
              nameAr: (m['nameAr'] ?? '').toString(),
              itemSide: (m['itemSide'] ?? '').toString(),
              price: (m['price'] as num?)?.toDouble() ?? 0.0,
              minQty: _toInt(m['minQty']),
              quantity: qty,
            ),
          ));
        }
        // Items added before the restore finished are kept (the server copy is older).
        if (_cart.isEmpty) {
          _cart.replaceAll(entries);
        } else {
          _restoring = false;
          _schedule();
        }
      }
    } finally {
      _restoring = false;
    }
  }

  /// Logout: stop saving and empty the local cart (the server copy is kept).
  void stop() {
    _active = false;
    _timer?.cancel();
    _pending = false;
    _restoring = true;
    _cart.clearAll();
    _restoring = false;
  }

  /// Saves any pending change right away (call before sending the orders).
  Future<void> flush() async {
    if (!_active) return;
    _timer?.cancel();
    await _sync();
  }

  /// Records the result of sending one price list of the cart as an order.
  Future<void> reportOrderResult({
    required int priceListId,
    required bool success,
    int? requestId,
    String? orderNumber,
    String? message,
  }) async {
    if (!_active) return;
    await _api.cartOrderResult(
      priceListId: priceListId,
      success: success,
      requestId: requestId,
      orderNumber: orderNumber,
      message: message,
    );
  }

  void _onCartChanged() {
    if (!_active || _restoring) return;
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    _timer = Timer(_debounce, _sync);
  }

  Future<void> _sync() async {
    if (!_active) return;
    if (_syncing) {
      _pending = true; // a newer snapshot is sent when the current call ends
      return;
    }
    _syncing = true;
    try {
      do {
        _pending = false;
        await _api.syncCart(_cart.toSyncItems());
      } while (_pending && _active);
    } finally {
      _syncing = false;
    }
  }

  int _toInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '') ?? double.tryParse(v?.toString() ?? '')?.toInt() ?? 0;
  }
}
