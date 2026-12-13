import '../services/api_service.dart';
import '../services/storage_service.dart';

class UserSession {
  static final UserSession instance = UserSession._internal();
  UserSession._internal();

  bool canViewPrices = true;
  String userType = 'CUSTOMER';

  // MANSTOCK & general permissions
  bool canAccessStockApp = false;
  bool canPurchaseDelivery = false;
  bool canReturnDelivery = false;
  bool canStockCount = false;
  bool canViewItemCard = false;
  bool canChangeLocation = false;
  bool canReviewDeliveryInvoices = false;
  bool canPrepareOrders = false;

  Future<void> load() async {
    final storage = StorageService();
    final userData = await storage.getUserData();
    userType = await storage.getUserType() ?? 'CUSTOMER';
    if (userData != null) {
      if (userType == 'CUSTOMER_EMP' || userData['type'] == 'CUSTOMER_EMP') {
        var viewPrices = userData['canViewPrices'];
        if (viewPrices == 0 || viewPrices == '0' || viewPrices == false) {
          canViewPrices = false;
        } else {
          canViewPrices = true;
        }
      } else {
        canViewPrices = true;
      }

      // Load MANSTOCK permissions
      canAccessStockApp = _toBool(userData['canAccessStockApp']);
      canPurchaseDelivery = _toBool(userData['canPurchaseDelivery']);
      canReturnDelivery = _toBool(userData['canReturnDelivery']);
      canStockCount = _toBool(userData['canStockCount']);
      canViewItemCard = _toBool(userData['canViewItemCard']);
      canChangeLocation = _toBool(userData['canChangeLocation']);
      canReviewDeliveryInvoices = _toBool(userData['canReviewDeliveryInvoices']);
      canPrepareOrders = _toBool(userData['canPrepareOrders']);
    } else {
      canViewPrices = true;
      _resetPermissions();
    }
  }

  /// Re-reads the staff permissions from the server so a change made by the admin
  /// applies without logging out. Returns true when something changed.
  Future<bool> refreshStaffPermissions() async {
    if (userType != 'MANSTOCK' && userType != 'ADMIN') return false;
    final result = await ApiService().getMyLocations();
    final perms = result['permissions'];
    if (result['success'] != true || perms is! Map) return false;

    final before = [canAccessStockApp, canPurchaseDelivery, canReturnDelivery, canStockCount,
        canViewItemCard, canChangeLocation, canReviewDeliveryInvoices, canPrepareOrders];
    canAccessStockApp = _toBool(perms['canAccessStockApp']);
    canPurchaseDelivery = _toBool(perms['canPurchaseDelivery']);
    canReturnDelivery = _toBool(perms['canReturnDelivery']);
    canStockCount = _toBool(perms['canStockCount']);
    canViewItemCard = _toBool(perms['canViewItemCard']);
    canChangeLocation = _toBool(perms['canChangeLocation']);
    canReviewDeliveryInvoices = _toBool(perms['canReviewDeliveryInvoices']);
    canPrepareOrders = _toBool(perms['canPrepareOrders']);
    final after = [canAccessStockApp, canPurchaseDelivery, canReturnDelivery, canStockCount,
        canViewItemCard, canChangeLocation, canReviewDeliveryInvoices, canPrepareOrders];

    // keep the saved login data in step, so the next app start uses the new permissions
    final storage = StorageService();
    final userData = await storage.getUserData();
    if (userData != null) {
      for (final key in [
        'canAccessStockApp', 'canPurchaseDelivery', 'canReturnDelivery', 'canStockCount',
        'canViewItemCard', 'canChangeLocation', 'canReviewDeliveryInvoices', 'canPrepareOrders',
      ]) {
        userData[key] = perms[key];
      }
      await storage.saveUserData(userData);
    }

    for (int i = 0; i < before.length; i++) {
      if (before[i] != after[i]) return true;
    }
    return false;
  }

  bool _toBool(dynamic value) {
    if (value == null) return false;
    return value == 1 || value == '1' || value == true || value.toString() == 'true';
  }

  void _resetPermissions() {
    canAccessStockApp = false;
    canPurchaseDelivery = false;
    canReturnDelivery = false;
    canStockCount = false;
    canViewItemCard = false;
    canChangeLocation = false;
    canReviewDeliveryInvoices = false;
    canPrepareOrders = false;
  }
}
