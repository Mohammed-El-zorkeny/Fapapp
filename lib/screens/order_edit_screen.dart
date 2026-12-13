import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../models/order_details_model.dart';
import '../services/api_service.dart';
import '../utils/app_colors.dart';
import '../utils/user_session.dart';
import '../utils/auth_theme.dart';
import '../widgets/brand_widgets.dart';
import 'package:flutter_slidable/flutter_slidable.dart';

class OrderEditScreen extends StatefulWidget {
  final int orderId;
  const OrderEditScreen({super.key, required this.orderId});

  @override
  State<OrderEditScreen> createState() => _OrderEditScreenState();
}

class _OrderEditScreenState extends State<OrderEditScreen>
    with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  OrderDetailsModel? _orderDetails;
  OrderDetailsModel? _originalOrderDetails;
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();

  List<OrderItem> _filteredSelectedItems = [];
  List<AvailableItem> _filteredAvailableItems = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _searchController.addListener(_applyFilters);
    _loadOrderDetails();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  void _applyFilters() {
    if (_orderDetails == null) return;
    final query = _searchController.text.toLowerCase();

    setState(() {
      _filteredSelectedItems = _orderDetails!.selectedItems.where((item) {
        final matchesQuery =
            item.nameAr.toLowerCase().contains(query) ||
            item.itemCode.toLowerCase().contains(query);
        return matchesQuery;
      }).toList();

      _filteredAvailableItems = _orderDetails!.availableItems.where((item) {
        final matchesQuery =
            item.nameAr.toLowerCase().contains(query) ||
            item.itemCode.toLowerCase().contains(query);
        return matchesQuery;
      }).toList();
    });
  }

  void _loadOrderDetails() async {
    setState(() => _isLoading = true);

    final response = await ApiService().getOrderDetails(widget.orderId);
    if (response['success'] == true && response['data'] != null) {
      if (mounted) {
        setState(() {
          _orderDetails = OrderDetailsModel.fromJson(response['data']);
          _originalOrderDetails = OrderDetailsModel.fromJson(
            response['data'],
          ); // Store original for ACTION calculation
          _applyFilters();
          _isLoading = false;
        });
      }
    } else {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(response['message'] ?? 'حدث خطأ')),
        );
      }
    }
  }

  void _recalculateTotal() {
    if (_orderDetails == null) return;
    double newTotal = 0;
    for (var item in _orderDetails!.selectedItems) {
      item.totalValue = item.qty * item.price;
      newTotal += item.totalValue;
    }
    setState(() {
      _orderDetails!.orderInfo.orderTotal = newTotal;
    });
  }

  void _saveChanges() async {
    if (_orderDetails == null || _originalOrderDetails == null) return;
    setState(() => _isLoading = true);

    List<Map<String, dynamic>> itemsPayload = [];

    // Check for ADD and UPDATE
    for (var currentItem in _orderDetails!.selectedItems) {
      if (currentItem.dtlId == null || currentItem.dtlId == 0) {
        // ADD
        itemsPayload.add({
          "action": "ADD",
          "itemId": currentItem.itemId,
          "qty": currentItem.qty,
        });
      } else {
        // UPDATE
        final originalItemList = _originalOrderDetails!.selectedItems
            .where((element) => element.dtlId == currentItem.dtlId)
            .toList();
        final originalItem = originalItemList.isNotEmpty
            ? originalItemList[0]
            : null;

        if (originalItem != null && originalItem.qty != currentItem.qty) {
          itemsPayload.add({
            "action": "UPDATE",
            "dtlId": currentItem.dtlId,
            "qty": currentItem.qty,
          });
        }
      }
    }

    // Check for DELETE
    for (var originalItem in _originalOrderDetails!.selectedItems) {
      final stillExists = _orderDetails!.selectedItems.any(
        (element) => element.dtlId == originalItem.dtlId,
      );
      if (!stillExists && originalItem.dtlId != null) {
        itemsPayload.add({"action": "DELETE", "dtlId": originalItem.dtlId});
      }
    }

    if (itemsPayload.isEmpty) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('لم يتم تعديل أي بيانات')));
      return;
    }

    final response = await ApiService().updateOrderDetails(
      orderId: _orderDetails!.orderInfo.orderId,
      items: itemsPayload,
    );

    if (mounted) {
      setState(() => _isLoading = false);
      if (response['success']) {
        final data = response['data']?['summary'] ?? {};
        final newTotal =
            data['newTotal'] ?? _orderDetails!.orderInfo.orderTotal;

        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Column(
              children: [
                const Icon(Icons.check_circle, color: BrandColors.crimson, size: 50),
                const SizedBox(height: 10),
                Text(
                  response['message'] ?? 'تم تعديل الطلب بنجاح',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('تم حفظ التعديلات ويمكنك متابعتها الآن'),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'تم التحديث بـ ${newTotal} ج.م',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: BrandColors.crimson,
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context); // Close dialog
                    Navigator.pop(context, true); // Go back to orders
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: BrandColors.crimson,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'عودة للطلبات',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response['message'] ?? 'فشل الحفظ'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: BrandColors.background,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              BrandHeader(
                title: 'تعديل الطلب',
                subtitle: _orderDetails == null ? null : 'طلب ${_orderDetails!.orderInfo.autoNumberBra}',
              ),
              Expanded(
                child: _isLoading
                    ? const BrandLoadingList(count: 5, height: 84)
                    : _orderDetails == null
                        ? const BrandEmpty(
                            icon: Icons.receipt_long_outlined,
                            title: 'لم يتم العثور على بيانات',
                          )
                        : Column(
                            children: [
                              _buildOrderSummaryCard(),
                              const SizedBox(height: 12),
                              AnimatedBuilder(
                                animation: _tabController,
                                builder: (context, _) => BrandTabs(
                                  labels: const ['الأصناف المحددة', 'إضافة أصناف'],
                                  counts: [_orderDetails!.selectedItems.length, null],
                                  index: _tabController.index,
                                  onTap: (i) => _tabController.animateTo(i),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                                child: BrandSearchField(
                                  controller: _searchController,
                                  hint: 'ابحث بالاسم أو الكود',
                                ),
                              ),
                              Expanded(
                                child: TabBarView(
                                  controller: _tabController,
                                  children: [
                                    _buildSelectedItemsList(),
                                    _buildAvailableItemsList(),
                                  ],
                                ),
                              ),
                            ],
                          ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: (_isLoading || _orderDetails == null) ? null : _buildBottomBar(),
      ),
    );
  }

  double get _originalTotal {
    if (_originalOrderDetails == null) return 0;
    double t = 0;
    for (final i in _originalOrderDetails!.selectedItems) {
      t += i.qty * i.price;
    }
    return t;
  }

  Widget _buildBottomBar() {
    final bool showPrices = UserSession.instance.canViewPrices;
    final double total = _orderDetails!.orderInfo.orderTotal;
    final double before = _originalTotal;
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
                    Text(showPrices ? 'الإجمالي بعد التعديل' : 'عدد الأصناف',
                        style: TextStyle(fontSize: 12, color: BrandColors.ink60)),
                    Text(
                      showPrices
                          ? '${brandMoney(total)} ج.م'
                          : '${_orderDetails!.selectedItems.length} صنف',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: BrandColors.ink),
                    ),
                  ],
                ),
              ),
              if (showPrices && (before - total).abs() > 0.001)
                BrandChip('كان ${brandMoney(before)}', tone: BrandTone.grey),
              if (showPrices) ...[
                const SizedBox(width: 8),
                BrandChip('${_orderDetails!.selectedItems.length} صنف', tone: BrandTone.crimson),
              ],
            ],
          ),
          const SizedBox(height: 12),
          BrandButton(
            'مراجعة وحفظ التعديلات',
            icon: Icons.fact_check_outlined,
            onTap: _showOrderSummaryBottomSheet,
          ),
        ],
      ),
    );
  }

  void _showOrderSummaryBottomSheet() {
    if (_orderDetails == null) return;
    final bool showPrices = UserSession.instance.canViewPrices;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.85,
        decoration: const BoxDecoration(
          color: BrandColors.background,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(color: BrandColors.ink.withOpacity(0.12), borderRadius: BorderRadius.circular(10)),
              ),
              const SizedBox(height: 16),
              const Text('مراجعة وتأكيد التعديلات',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: BrandColors.ink)),
              const SizedBox(height: 4),
              Text('${_orderDetails!.selectedItems.length} صنف في الطلب',
                  style: TextStyle(fontSize: 12, color: BrandColors.ink60)),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  itemCount: _orderDetails!.selectedItems.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = _orderDetails!.selectedItems[index];
                    final bool isNew = item.dtlId == null || item.dtlId == 0;
                    return BrandCard(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.nameAr,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: BrandColors.ink)),
                                const SizedBox(height: 2),
                                Text(
                                  showPrices
                                      ? '${item.qty} × ${brandMoney(item.price)} ج.م'
                                      : 'الكمية: ${item.qty}',
                                  style: TextStyle(fontSize: 12, color: BrandColors.ink60),
                                ),
                              ],
                            ),
                          ),
                          if (isNew) ...[
                            const BrandChip('جديد', tone: BrandTone.ok),
                            const SizedBox(width: 8),
                          ],
                          if (showPrices)
                            Text(brandMoney(item.qty * item.price),
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: BrandColors.ink)),
                        ],
                      ),
                    );
                  },
                ),
              ),
              BrandBottomPanel(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (showPrices)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text('الإجمالي', style: TextStyle(fontSize: 14, color: BrandColors.ink60)),
                            ),
                            Text('${brandMoney(_orderDetails!.orderInfo.orderTotal)} ج.م',
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: BrandColors.crimson)),
                          ],
                        ),
                      ),
                    BrandButton(
                      'تأكيد وحفظ التعديلات',
                      icon: Icons.check_rounded,
                      onTap: () {
                        Navigator.pop(context); // Close bottom sheet first
                        _saveChanges(); // Shows loading in main screen
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOrderSummaryCard() {
    final info = _orderDetails!.orderInfo;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: BrandHero(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('طلب ${info.autoNumberBra}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 4),
                  Text(info.invDate, style: TextStyle(color: Colors.white.withOpacity(0.72), fontSize: 12)),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.14), borderRadius: BorderRadius.circular(99)),
                  child: Text(info.statusAr,
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                ),
                if (UserSession.instance.canViewPrices) ...[
                  const SizedBox(height: 8),
                  BrandHeroStat('قيمة الطلب', '${brandMoney(info.orderTotal)} ج.م'),
                ],
              ],
            ),
          ],
        ),
      ),
    ).animate().fadeIn();
  }

  /// Removes [item] from the order and offers an undo.
  void _removeSelectedItem(OrderItem item) {
    final deletedIndex = _orderDetails!.selectedItems.indexWhere((i) => i.itemId == item.itemId);
    if (deletedIndex == -1) return;
    setState(() {
      _orderDetails!.selectedItems.removeAt(deletedIndex);
      _recalculateTotal();
      _applyFilters();
    });

    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 8),
        behavior: SnackBarBehavior.floating,
        backgroundColor: BrandColors.ink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Text('تم حذف ${item.nameAr}', maxLines: 1, overflow: TextOverflow.ellipsis),
        action: SnackBarAction(
          label: 'تراجع',
          textColor: BrandColors.gold,
          onPressed: () {
            if (!mounted) return;
            setState(() {
              final at = deletedIndex.clamp(0, _orderDetails!.selectedItems.length);
              _orderDetails!.selectedItems.insert(at, item);
              _recalculateTotal();
              _applyFilters();
            });
          },
        ),
      ),
    );
  }

  Widget _sideChip(String? side) {
    final s = (side ?? '').trim().toUpperCase();
    if (s.isEmpty) return const SizedBox.shrink();
    return BrandChip(s, tone: BrandTone.blue);
  }

  Widget _itemTexts(String name, String code, String? side, double price) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: BrandColors.ink, height: 1.35)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(code, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: BrandColors.ink60)),
            _sideChip(side),
            if (UserSession.instance.canViewPrices)
              Text('${brandMoney(price)} ج.م',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: BrandColors.crimson)),
          ],
        ),
      ],
    );
  }

  Widget _buildSelectedItemsList() {
    final items = _filteredSelectedItems;
    if (items.isEmpty) {
      return BrandEmpty(
        icon: Icons.inventory_2_outlined,
        title: _searchController.text.isEmpty ? 'لا توجد أصناف في الطلب' : 'لا توجد نتائج',
        subtitle: _searchController.text.isEmpty ? 'أضف أصنافًا من تبويب "إضافة أصناف"' : null,
        actionText: _searchController.text.isEmpty ? 'إضافة أصناف' : null,
        onAction: _searchController.text.isEmpty ? () => _tabController.animateTo(1) : null,
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = items[index];
        return Slidable(
          key: ValueKey(item.itemId),
          startActionPane: ActionPane(
            motion: const ScrollMotion(),
            extentRatio: 0.25,
            children: [
              SlidableAction(
                onPressed: (_) => _removeSelectedItem(item),
                backgroundColor: BrandColors.crimson,
                foregroundColor: Colors.white,
                icon: Icons.delete_outline_rounded,
                label: 'حذف',
                borderRadius: BorderRadius.circular(20),
              ),
            ],
          ),
          child: BrandCard(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(child: _itemTexts(item.nameAr, item.itemCode, item.itemSide, item.price)),
                const SizedBox(width: 10),
                BrandStepper(
                  value: item.qty,
                  onIncrement: () => setState(() {
                    item.qty++;
                    _recalculateTotal();
                  }),
                  onDecrement: () {
                    if (item.qty > 1) {
                      setState(() {
                        item.qty--;
                        _recalculateTotal();
                      });
                    } else {
                      _removeSelectedItem(item);
                    }
                  },
                  onValueTap: () => _showSelectedQuantityDialog(context, item),
                ),
              ],
            ),
          ),
        ).animate().fadeIn(delay: Duration(milliseconds: 30 * (index < 10 ? index : 10)));
      },
    );
  }

  Widget _buildAvailableItemsList() {
    final items = _filteredAvailableItems;
    if (items.isEmpty) {
      return const BrandEmpty(icon: Icons.search_off_rounded, title: 'لا توجد أصناف متاحة');
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = items[index];
        final selected = _orderDetails!.selectedItems.where((i) => i.itemId == item.itemId).toList();
        final int inOrder = selected.isEmpty ? 0 : selected.first.qty;
        return BrandCard(
          padding: const EdgeInsets.all(14),
          onTap: () => _showAvailableQuantityDialog(context, item),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _itemTexts(item.nameAr, item.itemCode, item.itemSide, item.price),
                    if (inOrder > 0 || item.minQty > 0) ...[
                      const SizedBox(height: 6),
                      Wrap(spacing: 6, children: [
                        if (inOrder > 0) BrandChip('في الطلب: $inOrder', tone: BrandTone.ok),
                        if (item.minQty > 0) BrandChip('الحد الأدنى ${item.minQty}', tone: BrandTone.warn),
                      ]),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: BrandColors.crimson08, borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.add_rounded, color: BrandColors.crimson),
              ),
            ],
          ),
        ).animate().fadeIn(delay: Duration(milliseconds: 30 * (index < 10 ? index : 10)));
      },
    );
  }

  /// Shared quantity sheet used by both tabs. Returns the chosen quantity or null.
  Future<int?> _askQuantity({
    required String title,
    required String code,
    required double price,
    required int initial,
    required String confirmText,
    int minQty = 0,
  }) {
    int qty = initial;
    final controller = TextEditingController(text: '$initial');
    return showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: StatefulBuilder(
            builder: (context, setSheet) {
              void setQty(int v) {
                if (v < 1) return;
                setSheet(() {
                  qty = v;
                  controller.text = '$v';
                  controller.selection = TextSelection.collapsed(offset: controller.text.length);
                });
              }

              final bool belowMin = minQty > 0 && qty < minQty;
              return Container(
                padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + MediaQuery.of(context).padding.bottom),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 5,
                        decoration: BoxDecoration(color: BrandColors.ink.withOpacity(0.12), borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: BrandColors.ink)),
                    const SizedBox(height: 4),
                    Text(
                      UserSession.instance.canViewPrices ? '$code  •  ${brandMoney(price)} ج.م' : code,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: BrandColors.ink60),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _qtyButton(Icons.remove_rounded, () => setQty(qty - 1)),
                        SizedBox(
                          width: 96,
                          child: TextField(
                            controller: controller,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: BrandColors.ink),
                            decoration: const InputDecoration(border: InputBorder.none),
                            onChanged: (v) {
                              final n = int.tryParse(v);
                              if (n != null && n > 0) setSheet(() => qty = n);
                            },
                          ),
                        ),
                        _qtyButton(Icons.add_rounded, () => setQty(qty + 1)),
                      ],
                    ),
                    if (minQty > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Center(
                          child: BrandChip('الحد الأدنى للكمية $minQty', tone: belowMin ? BrandTone.crimson : BrandTone.warn),
                        ),
                      ),
                    if (UserSession.instance.canViewPrices) ...[
                      const SizedBox(height: 12),
                      Text('الإجمالي: ${brandMoney(qty * price)} ج.م',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: BrandColors.ink)),
                    ],
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: BrandButton('إلغاء', secondary: true, onTap: () => Navigator.pop(context)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: BrandButton(
                            confirmText,
                            onTap: () {
                              if (belowMin) {
                                ScaffoldMessenger.of(this.context).showSnackBar(
                                  SnackBar(content: Text('عفوًا، الحد الأدنى للكمية هو $minQty')),
                                );
                                return;
                              }
                              Navigator.pop(context, qty);
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _qtyButton(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(color: BrandColors.crimson08, borderRadius: BorderRadius.circular(14)),
        child: Icon(icon, color: BrandColors.crimson),
      ),
    );
  }

  Future<void> _showSelectedQuantityDialog(BuildContext context, OrderItem item) async {
    final qty = await _askQuantity(
      title: item.nameAr,
      code: item.itemCode,
      price: item.price,
      initial: item.qty,
      confirmText: 'تأكيد',
    );
    if (qty == null || !mounted) return;
    setState(() {
      item.qty = qty;
      _recalculateTotal();
    });
  }

  Future<void> _showAvailableQuantityDialog(BuildContext context, AvailableItem item) async {
    final qty = await _askQuantity(
      title: item.nameAr,
      code: item.itemCode,
      price: item.price,
      initial: item.minQty > 0 ? item.minQty : 1,
      minQty: item.minQty,
      confirmText: 'إضافة للطلب',
    );
    if (qty == null || !mounted) return;
    item.tempQty = qty;
    _addItemToSelected(item);
  }

  void _addItemToSelected(AvailableItem availableItem) {
    // Check if item already selected
    final existingIndex = _orderDetails!.selectedItems.indexWhere(
      (i) => i.itemId == availableItem.itemId,
    );

    setState(() {
      if (existingIndex >= 0) {
        _orderDetails!.selectedItems[existingIndex].qty +=
            availableItem.tempQty;
      } else {
        _orderDetails!.selectedItems.add(
          OrderItem(
            itemId: availableItem.itemId,
            itemCode: availableItem.itemCode,
            nameAr: availableItem.nameAr,
            nameEn: availableItem.nameEn,
            itemSide: availableItem.itemSide,
            qty: availableItem.tempQty,
            price: availableItem.price,
            totalValue: availableItem.price * availableItem.tempQty,
          ),
        );
      }

      // Reset temp qty
      availableItem.tempQty = 1;
      _recalculateTotal();
      _applyFilters();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تمت إضافة الصنف بنجاح'),
        duration: Duration(seconds: 1),
        backgroundColor: BrandColors.ink,
      ),
    );
  }
}

class DottedLinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const double dashHeight = 3, dashSpace = 2, startY = 0;
    final paint = Paint()
      ..color = AppColors.primary.withOpacity(0.5)
      ..strokeWidth = 1;

    double currentY = startY;
    while (currentY < size.height) {
      canvas.drawLine(
        Offset(0, currentY),
        Offset(0, currentY + dashHeight),
        paint,
      );
      currentY += dashHeight + dashSpace;
    }
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}
