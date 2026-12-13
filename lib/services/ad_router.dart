import 'package:flutter/material.dart';
import '../screens/ad_details_screen.dart';
import '../screens/group_items_screen.dart';
import '../screens/report_details_screen.dart';
import '../screens/reports_screen.dart';
import 'api_service.dart';

/// What a tap on an ad opens (APP_ADVERTISEMENTS.SCREEN_NAME, set from APEX page 32):
///   PRICE_LISTS      the price lists screen
///   PRICE_LIST       a price list                          (referenceId = price list id)
///   PRICE_LIST_ITEM  a price list on the quantity sheet of an item (referenceId = list id, itemId = item id)
///   GROUP            all the items of a group in the customer's lists (referenceId = group id)
///   anything else    the ad details screen
class AdRouter {
  static int? _int(dynamic v) => v == null ? null : (v is int ? v : int.tryParse(v.toString()));

  static Future<void> open(BuildContext context, Map<String, dynamic> ad) async {
    final String screen = (ad['screenName'] ?? '').toString().trim().toUpperCase();
    final int? ref = _int(ad['referenceId']);
    final int? itemId = _int(ad['itemId']);

    switch (screen) {
      case 'PRICE_LISTS':
        Navigator.push(context, MaterialPageRoute(builder: (_) => const ReportsScreen()));
        return;
      case 'GROUP':
        if (ref != null) {
          Navigator.push(context, MaterialPageRoute(builder: (_) => GroupItemsScreen(groupId: ref)));
          return;
        }
        break;
      case 'PRICE_LIST':
      case 'PRICE_LIST_ITEM':
        if (ref != null) {
          await _openPriceList(context, ref, screen == 'PRICE_LIST_ITEM' ? itemId : null);
          return;
        }
        break;
    }
    Navigator.push(context, MaterialPageRoute(builder: (_) => AdDetailsScreen(ad: ad)));
  }

  /// Opens the list only when it is one of the customer's lists (the name comes from there too).
  static Future<void> _openPriceList(BuildContext context, int priceListId, int? itemId) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    final res = await ApiService().getPriceLists();
    navigator.pop();

    Map<String, dynamic>? list;
    if (res['success'] == true) {
      for (final l in (res['data'] as List? ?? [])) {
        if (_int((l as Map)['id']) == priceListId) {
          list = Map<String, dynamic>.from(l);
          break;
        }
      }
    }
    if (list == null) {
      messenger.showSnackBar(const SnackBar(content: Text('هذا الكشف غير متاح لك حاليًا')));
      return;
    }
    navigator.push(MaterialPageRoute(
      builder: (_) => ReportDetailsScreen(
        priceListId: priceListId,
        priceListName: (list!['nameAr'] ?? '').toString(),
        initialItemId: itemId,
      ),
    ));
  }
}
