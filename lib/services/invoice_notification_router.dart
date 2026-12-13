import 'package:flutter/material.dart';
import '../screens/delivery_invoice_detail_screen.dart';
import '../screens/order_preparation_screen.dart';
import 'api_service.dart';

/// Opens the invoice of an "invoice changed" notification:
///   PREP_INVOICE   -> preparation screen of the invoice (the user's items)
///   REVIEW_INVOICE -> review screen of the invoice
class InvoiceNotificationRouter {
  static const String prepScreen = 'PREP_INVOICE';
  static const String reviewScreen = 'REVIEW_INVOICE';

  static bool handles(String? screenName) =>
      screenName == prepScreen || screenName == reviewScreen;

  /// Returns false when the invoice could not be opened.
  static Future<bool> open(NavigatorState navigator, String screenName, dynamic referenceId) async {
    final int invoiceId = int.tryParse(referenceId?.toString() ?? '') ?? 0;
    if (invoiceId <= 0) return false;

    final res = await ApiService().getInvoiceHeader(invoiceId);
    if (res['success'] != true || res['data'] == null) {
      final ctx = navigator.context;
      if (ctx.mounted) {
        ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(
          SnackBar(content: Text(res['message']?.toString() ?? 'تعذر فتح الفاتورة')),
        );
      }
      return false;
    }

    final invoice = Map<String, dynamic>.from(res['data'] as Map);
    navigator.push(
      MaterialPageRoute(
        builder: (_) => screenName == prepScreen
            ? PreparationInvoiceDetailScreen(invoice: invoice)
            : DeliveryInvoiceDetailScreen(invoice: invoice),
      ),
    );
    return true;
  }
}
