import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import '../utils/app_colors.dart';
import '../utils/auth_theme.dart';
import '../widgets/brand_widgets.dart';
import '../utils/cart_provider.dart';
import '../utils/user_session.dart';
import '../services/api_service.dart';
import '../services/cart_sync_service.dart';
import 'orders_screen.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final CartProvider _cart = CartProvider.instance;
  final ApiService _apiService = ApiService();
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();

  bool _isSendingOrders = false;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() => _searchQuery = _searchController.text.toLowerCase().trim());
    });
  }

  @override
  void dispose() {
    _notesController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _placeAllOrders() async {
    final groups = _cart.groups;
    if (groups.isEmpty) return;

    setState(() => _isSendingOrders = true);

    // Show progress dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(color: BrandColors.crimson),
              const SizedBox(height: 16),
              Text(
                'جاري إرسال ${groups.length} ${groups.length == 1 ? 'طلب' : 'طلبات'}...',
                style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );

    List<String> successOrders = [];
    List<String> failedOrders = [];
    final List<int> sentPriceLists = [];

    // Make sure the server has the latest cart before recording the order results
    await CartSyncService.instance.flush();

    for (final group in groups) {
      final items = group.entries
          .map((e) => {'itemId': e.item.id, 'qty': e.item.quantity})
          .toList();

      final result = await _apiService.createRequestInvoice(
        priceListId: group.priceListId,
        notes: _notesController.text.trim(),
        items: items,
      );

      if (result['success']) {
        final order = result['order'];
        final orderNumber = order?['autoNumber'] ?? order?['autoNumberBra'] ?? '---';
        successOrders.add('${group.priceListName}: #$orderNumber');
        sentPriceLists.add(group.priceListId);
        await CartSyncService.instance.reportOrderResult(
          priceListId: group.priceListId,
          success: true,
          requestId: int.tryParse('${order?['id'] ?? ''}'),
          orderNumber: '$orderNumber',
        );
      } else {
        final String reason = (result['message'] ??
                (result['authError'] == true ? 'انتهت الجلسة، يرجى تسجيل الدخول مرة أخرى' : 'فشل إرسال الطلب'))
            .toString();
        failedOrders.add('${group.priceListName}: $reason');
        await CartSyncService.instance.reportOrderResult(
          priceListId: group.priceListId,
          success: false,
          message: reason,
        );
      }
    }

    if (!mounted) return;
    Navigator.pop(context); // close loading dialog
    setState(() => _isSendingOrders = false);

    // Show results
    _showResultDialog(successOrders, failedOrders, sentPriceLists);
  }

  void _showResultDialog(List<String> successes, List<String> failures, List<int> sentPriceLists) {
    final allSuccess = failures.isEmpty;

    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Column(
            children: [
              Icon(
                allSuccess ? Icons.check_circle_rounded : Icons.info_rounded,
                color: allSuccess ? AppColors.success : AppColors.warning,
                size: 52,
              ),
              const SizedBox(height: 8),
              Text(
                allSuccess ? 'تم إرسال جميع الطلبات!' : 'نتيجة الإرسال',
                style: GoogleFonts.cairo(fontWeight: FontWeight.bold, fontSize: 18),
                textAlign: TextAlign.center,
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (successes.isNotEmpty) ...[
                Text('✅ تم بنجاح:', style: GoogleFonts.cairo(color: AppColors.success, fontWeight: FontWeight.bold)),
                ...successes.map((s) => Padding(
                  padding: const EdgeInsets.only(right: 8, top: 4),
                  child: Text(s, style: GoogleFonts.cairo(fontSize: 12, color: AppColors.textMedium)),
                )),
              ],
              if (failures.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('❌ فشل:', style: GoogleFonts.cairo(color: BrandColors.crimson, fontWeight: FontWeight.bold)),
                ...failures.map((f) => Padding(
                  padding: const EdgeInsets.only(right: 8, top: 4),
                  child: Text(f, style: GoogleFonts.cairo(fontSize: 12, color: BrandColors.crimson)),
                )),
              ],
            ],
          ),
          actions: [
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  if (successes.isNotEmpty) {
                    // Only the price lists that were sent leave the cart; failed ones stay to retry
                    for (final id in sentPriceLists) {
                      _cart.clearGroup(id);
                    }
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (_) => const OrdersScreen()),
                      (route) => route.isFirst,
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: BrandColors.crimson,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: Text(
                  successes.isNotEmpty ? 'الذهاب للطلبات' : 'حسناً',
                  style: GoogleFonts.cairo(color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _cart,
      builder: (context, _) {
        final allGroups = _cart.groups;

        // Filter groups/items by the search words (each word must match the name or the code)
        final filteredGroups = _searchQuery.isEmpty
            ? allGroups
            : allGroups.map((g) {
                final filteredEntries = g.entries.where((e) {
                  final name = e.item.nameAr.toLowerCase();
                  final code = e.item.itemCode.toLowerCase();
                  final words = _searchQuery.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
                  return words.every((word) => name.contains(word) || code.contains(word));
                }).toList();
                if (filteredEntries.isEmpty) return null;
                final subtotal = filteredEntries.fold(0.0, (s, e) => s + e.item.price * e.item.quantity);
                return (
                  priceListId: g.priceListId,
                  priceListName: g.priceListName,
                  entries: filteredEntries,
                  subtotal: subtotal,
                );
              }).whereType<({int priceListId, String priceListName, List<CartEntry> entries, double subtotal})>().toList();

        final int groupCount = allGroups.length;
        return Scaffold(
          backgroundColor: BrandColors.background,
          body: SafeArea(
            bottom: false,
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Column(
                children: [
                  BrandHeader(
                    title: 'سلة المشتريات',
                    subtitle: groupCount == 0
                        ? null
                        : '$groupCount ${groupCount == 1 ? 'كشف' : 'كشوفات'} · ${_cart.totalItemCount} صنف',
                    actions: [
                      if (!_cart.isEmpty)
                        BrandTile(
                          onTap: _confirmClearAll,
                          child: const Icon(Icons.delete_outline_rounded, color: BrandColors.crimson, size: 22),
                        ),
                    ],
                  ),
                  if (groupCount > 0)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: BrandSearchField(controller: _searchController, hint: 'ابحث في السلة بالاسم أو الكود'),
                    ),
                  Expanded(
                    child: groupCount == 0
                        ? BrandEmpty(
                            icon: Icons.shopping_cart_outlined,
                            title: 'السلة فارغة',
                            subtitle: 'اختر منتجات من الكشوفات لإضافتها',
                            actionText: 'تصفح الكشوفات',
                            onAction: () => Navigator.pop(context),
                          )
                        : filteredGroups.isEmpty
                            ? BrandEmpty(
                                icon: Icons.search_off_rounded,
                                title: 'لا توجد نتائج',
                                subtitle: '"$_searchQuery" غير موجود في السلة',
                                actionText: 'مسح البحث',
                                onAction: () => _searchController.clear(),
                              )
                            : ListView(
                                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                                children: [
                                  ...filteredGroups.asMap().entries.map((e) => _buildGroupCard(e.value, e.key)),
                                  _buildNotesField(),
                                ],
                              ),
                  ),
                  if (groupCount > 0) _buildCheckoutBar(groupCount),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _changeQty(CartEntry entry, int priceListId, String priceListName, int delta) {
    final int minQty = entry.item.minQty > 0 ? entry.item.minQty : 1;
    final int next = entry.item.quantity + delta;
    if (next < minQty) {
      _cart.removeItem(priceListId, entry.item.id);
      return;
    }
    entry.item.quantity = next;
    _cart.addOrUpdate(priceListId, priceListName, entry.item);
  }

  Widget _buildGroupCard(
    ({int priceListId, String priceListName, List<CartEntry> entries, double subtotal}) group,
    int index,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: BrandCard(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        child: Column(
          children: [
            Row(
              children: [
                const BrandIconBox(Icons.description_outlined, size: 34),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(group.priceListName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: BrandColors.ink)),
                ),
                GestureDetector(
                  onTap: () => _confirmClearGroup(group.priceListId, group.priceListName),
                  child: Text('حذف الكشف', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: BrandColors.ink40)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            ...group.entries.map((e) => _buildItemRow(e, group.priceListId, group.priceListName)),
            if (UserSession.instance.canViewPrices) ...[
              Divider(height: 16, color: BrandColors.line),
              Row(
                children: [
                  Expanded(child: Text('إجمالي الكشف', style: TextStyle(fontSize: 12, color: BrandColors.ink60))),
                  Text('${formatMoney(group.subtotal)} ج.م',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: BrandColors.ink)),
                ],
              ),
              const SizedBox(height: 4),
            ],
          ],
        ),
      ),
    ).animate().fadeIn(delay: (index * 60).ms, duration: 300.ms);
  }

  Widget _buildItemRow(CartEntry entry, int priceListId, String priceListName) {
    final double line = entry.item.price * entry.item.quantity;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: BrandColors.line))),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.item.nameAr,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: BrandColors.ink, height: 1.45)),
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: '#${entry.item.itemCode}'),
                    if (UserSession.instance.canViewPrices) ...[
                      TextSpan(text: '  ·  ${formatMoney(entry.item.price)} × ${entry.item.quantity} = '),
                      TextSpan(
                        text: formatMoney(line),
                        style: const TextStyle(color: BrandColors.crimson, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ]),
                  style: TextStyle(fontSize: 11.5, color: BrandColors.ink60),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          BrandStepper(
            value: entry.item.quantity,
            onIncrement: () => _changeQty(entry, priceListId, priceListName, 1),
            onDecrement: () => _changeQty(entry, priceListId, priceListName, -1),
          ),
        ],
      ),
    );
  }

  Widget _buildNotesField() {
    return TextField(
      controller: _notesController,
      maxLines: 3,
      minLines: 1,
      style: const TextStyle(fontSize: 14, color: BrandColors.ink),
      decoration: authInputDecoration(hint: 'ملاحظات على الطلبات (اختياري)').copyWith(
        prefixIcon: Icon(Icons.edit_note_rounded, color: BrandColors.ink40),
      ),
    );
  }

  Widget _buildCheckoutBar(int groupCount) {
    final bool prices = UserSession.instance.canViewPrices;
    final String label = groupCount == 1 ? 'إرسال الطلب' : (groupCount == 2 ? 'إرسال الطلبين' : 'إرسال $groupCount طلبات');
    return BrandBottomPanel(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${prices ? 'الإجمالي · ' : ''}$groupCount ${groupCount == 1 ? 'كشف' : 'كشوفات'} · ${_cart.totalItemCount} صنف',
                      style: TextStyle(fontSize: 12, color: BrandColors.ink60),
                    ),
                    if (prices)
                      Text.rich(
                        TextSpan(children: [
                          TextSpan(text: formatMoney(_cart.grandTotal), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                          TextSpan(text: '  ج.م', style: TextStyle(fontSize: 12, color: BrandColors.ink60)),
                        ]),
                        style: const TextStyle(color: BrandColors.ink),
                      ),
                  ],
                ),
              ),
              BrandChip(groupCount == 1 ? 'طلب واحد' : '$groupCount طلبات'),
            ],
          ),
          const SizedBox(height: 12),
          BrandButton(
            label,
            icon: Icons.send_rounded,
            loading: _isSendingOrders,
            onTap: _isSendingOrders ? null : () => _confirmPlaceOrders(groupCount),
          ),
        ],
      ),
    );
  }
  void _confirmPlaceOrders(int count) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 40, height: 4, decoration: BoxDecoration(color: BrandColors.line, borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: BrandColors.crimson08,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.send_rounded, color: BrandColors.crimson, size: 32),
              ),
              const SizedBox(height: 14),
              Text(
                'تأكيد الإرسال',
                style: GoogleFonts.cairo(fontSize: 18, fontWeight: FontWeight.bold, color: BrandColors.ink),
              ),
              const SizedBox(height: 8),
              Text(
                UserSession.instance.canViewPrices
                  ? 'سيتم إرسال $count ${count == 1 ? 'طلب' : 'طلبات'} بإجمالي ${formatMoney(_cart.grandTotal)} ج.م'
                  : 'سيتم إرسال $count ${count == 1 ? 'طلب' : 'طلبات'}',
                style: GoogleFonts.cairo(color: BrandColors.ink60, fontSize: 13),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFFE2E8F0)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: Text('إلغاء', style: GoogleFonts.cairo(color: BrandColors.ink60, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _placeAllOrders();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: BrandColors.crimson,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: Text('تأكيد وإرسال', style: GoogleFonts.cairo(color: Colors.white, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmClearAll() {
    showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('تأكيد المسح', style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
          content: Text('هل تريد مسح جميع المنتجات من السلة؟', style: GoogleFonts.cairo()),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text('إلغاء', style: GoogleFonts.cairo())),
            ElevatedButton(
              onPressed: () {
                _cart.clearAll();
                Navigator.pop(ctx);
              },
              style: ElevatedButton.styleFrom(backgroundColor: BrandColors.crimson),
              child: Text('مسح الكل', style: GoogleFonts.cairo(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmClearGroup(int priceListId, String name) {
    showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('حذف كشف', style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
          content: Text('حذف جميع منتجات كشف "$name"؟', style: GoogleFonts.cairo()),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text('إلغاء', style: GoogleFonts.cairo())),
            ElevatedButton(
              onPressed: () {
                _cart.clearGroup(priceListId);
                Navigator.pop(ctx);
              },
              style: ElevatedButton.styleFrom(backgroundColor: BrandColors.crimson),
              child: Text('حذف', style: GoogleFonts.cairo(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }
}
