import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import '../models/price_list_model.dart';
import '../services/api_service.dart';
import '../utils/app_colors.dart';
import '../utils/cart_provider.dart';
import '../utils/screenshot_protection_mixin.dart';
import '../utils/user_session.dart';
import '../utils/auth_theme.dart';
import '../widgets/brand_widgets.dart';
import 'cart_screen.dart';
import 'orders_screen.dart';

class ReportDetailsScreen extends StatefulWidget {
  final int priceListId;
  final String priceListName;
  final int? preselectedGroupId;
  /// Opens the quantity sheet of this item (DBS_STOCK_ITEMS.ID) once the items are loaded
  /// (ads and brand groups open the list on a given item).
  final int? initialItemId;

  const ReportDetailsScreen({
    super.key,
    required this.priceListId,
    required this.priceListName,
    this.preselectedGroupId,
    this.initialItemId,
  });

  @override
  State<ReportDetailsScreen> createState() => _ReportDetailsScreenState();
}

enum FilterState { all, selected, unselected }

class _ReportDetailsScreenState extends State<ReportDetailsScreen>
    with ScreenshotProtectionMixin {
  final ApiService _apiService = ApiService();
  List<PriceListItemModel> _items = [];
  List<PriceListItemModel> _filteredItems = [];
  bool _isLoading = true;
  String? _errorMessage;
  final TextEditingController _searchController = TextEditingController();
  FilterState _currentFilter = FilterState.all;

  // Group Filter State
  List<Map<String, dynamic>> _groups = [];
  Set<int> _selectedGroupIds = {};
  bool _isLoadingGroups = false;

  bool _initialItemHandled = false;

  // Cart State — delegated to global CartProvider
  CartProvider get _cartProvider => CartProvider.instance;

  // Local helpers for compatibility with existing item card logic
  Map<int, int> get _cartQtys => _cartProvider.getQuantitiesForList(widget.priceListId);

  double get _totalAmount {
    double total = 0;
    _cartQtys.forEach((itemId, qty) {
      final item = _cartProvider.getQuantitiesForList(widget.priceListId);
      // use item model from live _items list
      final model = _items.cast<PriceListItemModel?>().firstWhere(
        (i) => i?.id == itemId, orElse: () => null);
      if (model != null) total += model.price * qty;
    });
    return total;
  }

  // Convenience getter for number of items in cart for this price list
  int get _cartItemCount => _cartQtys.length;

  @override
  void initState() {
    super.initState();
    initScreenshotProtection();
    // Apply pre-selected group from home brand slider
    if (widget.preselectedGroupId != null) {
      _selectedGroupIds = {widget.preselectedGroupId!};
    }
    _fetchGroups();
    _fetchItems();
    _searchController.addListener(_applyFilters);
  }

  Future<void> _fetchGroups() async {
    setState(() => _isLoadingGroups = true);
    final result = await _apiService.getStockGroups();
    if (mounted) {
      setState(() {
        _isLoadingGroups = false;
        if (result['success']) {
          _groups = List<Map<String, dynamic>>.from(result['data']);
        }
      });
      // Auto-open filter sheet only if no group was pre-selected from outside
      if (_groups.isNotEmpty && widget.preselectedGroupId == null && widget.initialItemId == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _showGroupFilterSheet();
        });
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    disposeScreenshotProtection();
    super.dispose();
  }

  void _applyFilters() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredItems = _items.where((item) {
        final matchesQuery =
            item.nameAr.toLowerCase().contains(query) ||
            item.itemCode.toLowerCase().contains(query);
        if (!matchesQuery) return false;

        switch (_currentFilter) {
          case FilterState.selected:
            return item.quantity > 0;
          case FilterState.unselected:
            return item.quantity == 0;
          case FilterState.all:
            return true;
        }
      }).toList();
    });
  }


  Future<void> _fetchItems() async {
    setState(() => _isLoading = true);

    String? groupIdsStr;
    if (_selectedGroupIds.isNotEmpty) {
      groupIdsStr = _selectedGroupIds.join(',');
    }

    final result = await _apiService.getPriceListItems(
      widget.priceListId,
      groupIds: groupIdsStr,
    );

    if (!mounted) return;

    if (result['success']) {
      final List data = result['data']['items'];
      final items = data
          .map((json) => PriceListItemModel.fromJson(json))
          .toList();

      // Sync with global cart
      final savedQtys = _cartProvider.getQuantitiesForList(widget.priceListId);
      for (var item in items) {
        if (savedQtys.containsKey(item.id)) {
          item.quantity = savedQtys[item.id]!;
        }
      }

      setState(() {
        _items = items;
        _filteredItems = items;
        _isLoading = false;
      });
      _openInitialItem(items);
    } else {
      if (result['authError'] == true) {
        setState(() {
          _errorMessage = 'جلسة غير صالحة';
          _isLoading = false;
        });
      } else {
        setState(() {
          _errorMessage = result['message'];
          _isLoading = false;
        });
      }
    }
  }

  void _openInitialItem(List<PriceListItemModel> items) {
    if (widget.initialItemId == null || _initialItemHandled) return;
    _initialItemHandled = true;
    PriceListItemModel? target;
    for (final i in items) {
      if (i.id == widget.initialItemId) {
        target = i;
        break;
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (target != null) {
        _showQuantityDialog(context, target);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('هذا الصنف غير متاح في الكشف حاليًا')),
        );
      }
    });
  }

  void _updateQuantity(PriceListItemModel item, int newQty) {
    if (newQty < item.minQty && newQty != 0) return;
    setState(() => item.quantity = newQty);
    _cartProvider.addOrUpdate(widget.priceListId, widget.priceListName, item);
    _applyFilters();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _cartProvider,
      builder: (context, _) => _buildScaffold(),
    );
  }

  int get _selectedCount => _items.where((i) => i.quantity > 0).length;

  Widget _buildScaffold() {
    final int cartCount = _cartProvider.totalItemCount;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: BrandColors.background,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              BrandHeader(
                title: widget.priceListName,
                subtitle: _isLoading ? null : '${_items.length} صنف',
                actions: [
                  BrandTile(
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CartScreen())),
                    badge: cartCount,
                    child: Icon(
                      Icons.shopping_cart_outlined,
                      size: 21,
                      color: cartCount > 0 ? BrandColors.crimson : BrandColors.ink,
                    ),
                  ),
                ],
              ),

              // Search + brand filter
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: BrandSearchField(controller: _searchController, hint: 'ابحث بالاسم أو الكود'),
                    ),
                    const SizedBox(width: 10),
                    BrandTile(
                      size: 48,
                      onTap: _showGroupFilterSheet,
                      badge: _selectedGroupIds.length,
                      child: Icon(
                        Icons.directions_car_outlined,
                        size: 22,
                        color: _selectedGroupIds.isNotEmpty ? BrandColors.crimson : BrandColors.ink60,
                      ),
                    ),
                  ],
                ),
              ),

              // Selected / not selected filter + chosen brands
              _buildFilterRow(),
              const SizedBox(height: 12),

              // Items List
              Expanded(
                child: _isLoading || _isLoadingGroups
                    ? const BrandLoadingList(count: 6, height: 85)
                    : _errorMessage != null
                        ? BrandEmpty(
                            icon: Icons.cloud_off_rounded,
                            title: 'تعذر تحميل الأصناف',
                            subtitle: _errorMessage,
                            actionText: 'إعادة المحاولة',
                            onAction: _fetchItems,
                          )
                        : _filteredItems.isEmpty
                            ? BrandEmpty(
                                icon: Icons.search_off_rounded,
                                title: 'لا توجد أصناف',
                                subtitle: _currentFilter == FilterState.selected
                                    ? 'لم تختر أصنافًا من هذا الكشف بعد'
                                    : 'جرّب كلمة بحث أخرى أو ماركة مختلفة',
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                                itemCount: _filteredItems.length,
                                itemBuilder: (context, index) => _buildItemCard(_filteredItems[index]),
                              ),
              ),

              // Bottom Sticky Bar
              if (!_isLoading) _buildBottomBar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterRow() {
    Widget seg(String text, FilterState state) {
      final bool on = _currentFilter == state;
      return GestureDetector(
        onTap: () {
          setState(() => _currentFilter = state);
          _applyFilters();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: on ? BrandColors.crimson : Colors.white,
            borderRadius: BorderRadius.circular(99),
            boxShadow: on ? null : [BoxShadow(color: BrandColors.crimsonDeep.withOpacity(0.05), blurRadius: 8, offset: const Offset(0, 2))],
          ),
          child: Text(text,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: on ? Colors.white : BrandColors.ink60)),
        ),
      );
    }

    final chosenGroups = _groups.where((g) => _selectedGroupIds.contains(g['id'])).toList();
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          seg('الكل ${_items.length}', FilterState.all),
          const SizedBox(width: 8),
          seg('المختار $_selectedCount', FilterState.selected),
          const SizedBox(width: 8),
          seg('غير المختار', FilterState.unselected),
          for (final g in chosenGroups) ...[
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () {
                setState(() => _selectedGroupIds = {..._selectedGroupIds}..remove(g['id']));
                _fetchItems();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: BrandColors.crimson08,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: BrandColors.crimson.withOpacity(0.2)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text((g['nameAr'] ?? '').toString(),
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: BrandColors.crimson)),
                    const SizedBox(width: 4),
                    const Icon(Icons.close_rounded, size: 14, color: BrandColors.crimson),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // Item row layout is intentionally kept as before (name/code, side, price, dotted line, qty box).
  Widget _buildItemCard(PriceListItemModel item) {
    return Slidable(
      key: ValueKey(item.id),
      direction: Axis.horizontal,
      startActionPane: ActionPane(
        motion: const ScrollMotion(),
        extentRatio: 0.25,
        children: [
          SlidableAction(
            onPressed: (_) => _swipeDelete(item),
            backgroundColor: BrandColors.crimson,
            foregroundColor: Colors.white,
            icon: Icons.delete_outline_rounded,
            label: 'حذف',
            borderRadius: BorderRadius.circular(14),
          ),
        ],
      ),
      child: GestureDetector(
        onTap: () => _showQuantityDialog(context, item),
        behavior: HitTestBehavior.opaque,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          height: 85,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(color: BrandColors.crimsonDeep.withOpacity(0.05), blurRadius: 8, offset: const Offset(0, 2)),
            ],
          ),
          child: Row(
            children: [
              // Name and Code (Right side)
              Expanded(
                flex: 4,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.nameAr,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: BrandColors.ink, fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      const SizedBox(height: 4),
                      Text('#${item.itemCode}', style: TextStyle(color: BrandColors.ink40, fontSize: 11)),
                    ],
                  ),
                ),
              ),

              // Direction Column
              Container(
                width: 55,
                alignment: Alignment.center,
                child: Text(
                  item.itemSide.toUpperCase(),
                  style: TextStyle(
                    color: item.itemSide.toUpperCase() == 'L' ? const Color(0xFFD32F2F) : const Color(0xFF2196F3),
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),

              const SizedBox(width: 8),

              // Price Section
              if (UserSession.instance.canViewPrices)
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatMoney(item.price),
                      style: const TextStyle(color: BrandColors.ink, fontWeight: FontWeight.w600, fontSize: 14),
                    ),
                    Text('ج.م', style: TextStyle(fontSize: 10, color: BrandColors.ink40)),
                  ],
                ),

              const SizedBox(width: 12),

              // Dotted Line
              CustomPaint(size: const Size(1, 40), painter: DottedLinePainter()),

              // Quantity (Left side)
              Container(
                width: 50,
                margin: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: item.quantity > 0 ? BrandColors.crimson : const Color(0xFFE9E4E3),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(
                  child: Text(
                    '${item.quantity}',
                    style: TextStyle(
                      color: item.quantity > 0 ? Colors.white : BrandColors.ink40,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _swipeDelete(PriceListItemModel item) {
    if (item.quantity == 0) return;

    final int previousQty = item.quantity;
    _updateQuantity(item, 0); // Use common logic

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
            if (mounted) _updateQuantity(item, previousQty);
          },
        ),
      ),
    );
  }

  Future<void> _showQuantityDialog(BuildContext context, PriceListItemModel item) async {
    final bool inCart = item.quantity > 0;
    final int minQty = item.minQty > 0 ? item.minQty : 1;
    int qty = inCart ? item.quantity : minQty;
    final controller = TextEditingController(text: '$qty');
    final bool showPrices = UserSession.instance.canViewPrices;
    final String side = item.itemSide.trim().toUpperCase();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(sheetContext).viewInsets.bottom),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: StatefulBuilder(
            builder: (context, setSheet) {
              void setQty(int v) {
                if (v < minQty) v = minQty;
                setSheet(() {
                  qty = v;
                  controller.text = '$v';
                  controller.selection = TextSelection.collapsed(offset: controller.text.length);
                });
              }

              Widget bigBtn(IconData icon, VoidCallback onTap) => GestureDetector(
                    onTap: onTap,
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(color: BrandColors.crimson08, borderRadius: BorderRadius.circular(16)),
                      child: Icon(icon, color: BrandColors.crimson, size: 26),
                    ),
                  );

              Widget quick(int n) => GestureDetector(
                    onTap: () => setQty(qty + n),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(color: BrandColors.background, borderRadius: BorderRadius.circular(99)),
                      child: Text('+$n',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: BrandColors.ink)),
                    ),
                  );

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
                    Text(item.nameAr,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: BrandColors.ink, height: 1.4)),
                    const SizedBox(height: 8),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        BrandChip('#${item.itemCode}', tone: BrandTone.grey),
                        if (side.isNotEmpty) BrandChip(side, tone: BrandTone.blue),
                        if (showPrices) BrandChip('${brandMoney(item.price)} ج.م للقطعة', tone: BrandTone.grey),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        bigBtn(Icons.remove_rounded, () => setQty(qty - 1)),
                        SizedBox(
                          width: 100,
                          child: TextField(
                            controller: controller,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: BrandColors.ink),
                            decoration: const InputDecoration(border: InputBorder.none, hintText: '0'),
                            onChanged: (v) {
                              final n = int.tryParse(v);
                              if (n != null && n >= 0) setSheet(() => qty = n);
                            },
                          ),
                        ),
                        bigBtn(Icons.add_rounded, () => setQty(qty + 1)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [quick(5), const SizedBox(width: 8), quick(10), const SizedBox(width: 8), quick(20)],
                    ),
                    if (item.minQty > 0) ...[
                      const SizedBox(height: 12),
                      Center(
                        child: BrandChip('أقل كمية للطلب: ${item.minQty}',
                            tone: qty > 0 && qty < item.minQty ? BrandTone.crimson : BrandTone.warn),
                      ),
                    ],
                    if (showPrices) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(color: BrandColors.background, borderRadius: BorderRadius.circular(14)),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('الإجمالي', style: TextStyle(fontSize: 11, color: BrandColors.ink60)),
                                  Text('${brandMoney(qty * item.price)} ج.م',
                                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: BrandColors.ink)),
                                ],
                              ),
                            ),
                            Text('$qty × ${brandMoney(item.price)}', style: TextStyle(fontSize: 12, color: BrandColors.ink60)),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        if (inCart) ...[
                          Expanded(
                            child: BrandButton(
                              'إزالة',
                              icon: Icons.delete_outline_rounded,
                              secondary: true,
                              onTap: () {
                                Navigator.pop(sheetContext);
                                _swipeDelete(item);
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          flex: 2,
                          child: BrandButton(
                            inCart ? 'تحديث الكمية' : 'إضافة إلى السلة',
                            icon: Icons.shopping_cart_outlined,
                            onTap: () {
                              if (qty > 0 && qty < item.minQty) {
                                ScaffoldMessenger.of(this.context).showSnackBar(
                                  SnackBar(content: Text('عفوًا، الحد الأدنى للكمية هو ${item.minQty}')),
                                );
                                return;
                              }
                              _updateQuantity(item, qty);
                              Navigator.pop(sheetContext);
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

  Widget _buildBottomBar() {
    final int thisListCount = _cartQtys.length;
    final int globalCount = _cartProvider.totalItemCount;
    final bool showPrices = UserSession.instance.canViewPrices;

    return BrandBottomPanel(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(
                      '$thisListCount ${thisListCount == 1 ? 'صنف' : 'أصناف'} من هذا الكشف',
                      style: TextStyle(fontSize: 12, color: BrandColors.ink60),
                    ),
                    if (thisListCount > 0) ...[
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () {
                          _cartProvider.clearGroup(widget.priceListId);
                          setState(() {
                            for (var item in _items) {
                              item.quantity = 0;
                            }
                          });
                          _applyFilters();
                        },
                        child: const Text('مسح الكل',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: BrandColors.crimson)),
                      ),
                    ],
                  ],
                ),
                Text(
                  showPrices ? '${brandMoney(_totalAmount)} ج.م' : '$thisListCount ${thisListCount == 1 ? 'صنف' : 'أصناف'}',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: BrandColors.ink),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 150,
            child: BrandButton(
              globalCount > 0 ? 'عرض السلة ($globalCount)' : 'عرض السلة',
              icon: Icons.shopping_cart_outlined,
              onTap: globalCount == 0
                  ? null
                  : () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CartScreen())),
            ),
          ),
        ],
      ),
    );
  }

  // _showOrderSummaryBottomSheet removed — now handled centrally by CartScreen
  void _showOrderSummaryBottomSheet() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const CartScreen()));
  }

  void _unused_showOrderSummaryBottomSheet() {
    final TextEditingController notesController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          final items = _cartQtys.entries.map((e) {
            final data = _items.cast<PriceListItemModel?>().firstWhere((i) => i?.id == e.key, orElse: () => null);
            return {
              'id': e.key,
              'qty': e.value,
              'name': data?.nameAr ?? 'صنف #${e.key}',
              'price': data?.price ?? 0.0,
              'code': data?.itemCode ?? '---',
            };
          }).toList();

          return Container(
            height: MediaQuery.of(context).size.height * 0.85,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
            ),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 50,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'مراجعة وتأكيد الطلب',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const Divider(),

                  // Summary Header
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'عدد الأصناف: ${items.length}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'الإجمالي: ${formatMoney(_totalAmount)} جنيه',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Selected Items List
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: items.length,
                      separatorBuilder: (context, index) =>
                          const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final item = items[index];
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item['name'] as String,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                    Text(
                                      'كود: ${item['code']} | السعر: ${item['price']} ج.م',
                                      style: const TextStyle(
                                        color: Colors.grey,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'x${item['qty']}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(width: 15),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: Colors.red,
                                ),
                                onPressed: () {
                                  setModalState(() {
                                    final id = item['id'] as int;
                                    _cartProvider.removeItem(widget.priceListId, id);

                                    // Update main UI if item is visible
                                    final mainItem = _items
                                        .where((i) => i.id == id)
                                        .firstOrNull;
                                    if (mainItem != null) {
                                      setState(() => mainItem.quantity = 0);
                                    }
                                  });
                                  if (_cartProvider.isEmpty) Navigator.pop(context);
                                },
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),

                  // Notes Box
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: TextField(
                      controller: notesController,
                      maxLines: 2,
                      decoration: InputDecoration(
                        hintText: 'أضف ملاحظاتك هنا...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        filled: true,
                        fillColor: Colors.grey.shade50,
                      ),
                    ),
                  ),

                  // Action Buttons
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
                    child: SizedBox(
                      width: double.infinity,
                      height: 55,
                      child: ElevatedButton(
                        onPressed: () {
                          final selectedItems = _cartQtys.entries.map((e) {
                            final model = _items.cast<PriceListItemModel?>().firstWhere((i) => i?.id == e.key, orElse: () => null);
                            return PriceListItemModel(
                              id: e.key,
                              itemCode: model?.itemCode ?? '',
                              nameAr: model?.nameAr ?? '',
                              itemSide: '',
                              price: model?.price ?? 0.0,
                              minQty: 0,
                              quantity: e.value,
                            );
                          }).toList();
                          _createOrder(selectedItems, notesController.text);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                        child: const Text(
                          'تأكيد وإرسال الطلب',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _createOrder(
    List<PriceListItemModel> selectedItems,
    String notes,
  ) async {
    // Show loading
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      List<Map<String, dynamic>> itemsArray = selectedItems
          .map((item) => {"itemId": item.id, "qty": item.quantity})
          .toList();

      final result = await _apiService.createRequestInvoice(
        priceListId: widget.priceListId,
        notes: notes.trim(),
        items: itemsArray,
      );

      if (!mounted) return;
      Navigator.pop(context); // Close loading

      if (result['success']) {
        Navigator.pop(context); // Close creation dialog

        final order = result['order'];
        final orderNumber =
            order['autoNumber'] ?? order['autoNumberBra'] ?? '---';

        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Column(
              children: [
                const Icon(Icons.check_circle, color: Colors.green, size: 50),
                const SizedBox(height: 10),
                Text(
                  result['message'],
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('تم تسجيل طلبك ويمكنك متابعته الآن'),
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
                    'رقم الطلب: $orderNumber',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: AppColors.primary,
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
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(
                        builder: (_) => const OrdersScreen(),
                      ),
                      (route) => route.isFirst,
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'الذهاب للطلبات',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        );
      } else {
        // Show error from result
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('خطأ'),
            content: Text(result['message']),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('حاول مرة أخرى'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context); // Close loading
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('حدث خطأ غير متوقع: $e')));
    }
  }

  void _showGroupFilterSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _GroupFilterBottomSheet(
        groups: _groups,
        initialSelection: _selectedGroupIds,
        onApplied: (selected) {
          setState(() {
            _selectedGroupIds = selected;
          });
          _fetchItems();
        },
      ),
    );
  }

}

class _GroupFilterBottomSheet extends StatefulWidget {
  final List<Map<String, dynamic>> groups;
  final Set<int> initialSelection;
  final Function(Set<int>) onApplied;

  const _GroupFilterBottomSheet({
    required this.groups,
    required this.initialSelection,
    required this.onApplied,
  });

  @override
  State<_GroupFilterBottomSheet> createState() =>
      _GroupFilterBottomSheetState();
}

class _GroupFilterBottomSheetState extends State<_GroupFilterBottomSheet> {
  late Set<int> _tempSelected;

  @override
  void initState() {
    super.initState();
    _tempSelected = Set.from(widget.initialSelection);
  }

  void _toggleSelectAll() {
    setState(() {
      if (_tempSelected.length == widget.groups.length) {
        _tempSelected.clear();
      } else {
        _tempSelected = widget.groups.map((g) => g['id'] as int).toSet();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isAllSelected = widget.groups.isNotEmpty && _tempSelected.length == widget.groups.length;

    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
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

            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('اختر الماركة',
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: BrandColors.ink)),
                        Text('اعرض أصناف الماركات المختارة فقط',
                            style: TextStyle(fontSize: 12, color: BrandColors.ink60)),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: _toggleSelectAll,
                    child: Text(isAllSelected ? 'إلغاء الكل' : 'تحديد الكل',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: BrandColors.crimson)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Brands grid
            Expanded(
              child: widget.groups.isEmpty
                  ? const BrandEmpty(icon: Icons.directions_car_outlined, title: 'لا توجد ماركات متاحة')
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 0.9,
                      ),
                      itemCount: widget.groups.length,
                      itemBuilder: (context, index) {
                        final group = widget.groups[index];
                        final id = group['id'] as int;
                        final name = (group['nameAr'] ?? '').toString();
                        final code = (group['code'] ?? group['groupCode'] ?? '').toString().toUpperCase();
                        final isSelected = _tempSelected.contains(id);
                        final imagePath = _getGroupImagePath(code, name);

                        return GestureDetector(
                          onTap: () {
                            setState(() {
                              if (isSelected) {
                                _tempSelected.remove(id);
                              } else {
                                _tempSelected.add(id);
                              }
                            });
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            decoration: BoxDecoration(
                              color: isSelected ? const Color(0xFFFFFBFB) : Colors.white,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: isSelected ? BrandColors.crimson : Colors.transparent,
                                width: 1.5,
                              ),
                              boxShadow: [
                                BoxShadow(color: BrandColors.crimsonDeep.withOpacity(0.05), blurRadius: 8, offset: const Offset(0, 2)),
                              ],
                            ),
                            child: Stack(
                              children: [
                                Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox(
                                        width: 48,
                                        height: 48,
                                        child: imagePath != null
                                            ? Image.asset(
                                                imagePath,
                                                fit: BoxFit.contain,
                                                errorBuilder: (_, __, ___) =>
                                                    const BrandIconBox(Icons.directions_car_outlined, size: 48),
                                              )
                                            : const BrandIconBox(Icons.directions_car_outlined, size: 48),
                                      ),
                                      const SizedBox(height: 8),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 6),
                                        child: Text(
                                          name,
                                          textAlign: TextAlign.center,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                            color: isSelected ? BrandColors.crimson : BrandColors.ink,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (isSelected)
                                  const Positioned(
                                    top: 6,
                                    left: 6,
                                    child: Icon(Icons.check_circle_rounded, color: BrandColors.crimson, size: 18),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),

            // Actions
            BrandBottomPanel(
              child: Row(
                children: [
                  Expanded(
                    child: BrandButton(
                      'مسح',
                      secondary: true,
                      onTap: _tempSelected.isEmpty ? null : () => setState(() => _tempSelected.clear()),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: BrandButton(
                      _tempSelected.isEmpty ? 'عرض كل الأصناف' : 'عرض أصناف ${_tempSelected.length} ماركة',
                      onTap: () {
                        widget.onApplied(_tempSelected);
                        Navigator.pop(context);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DottedLinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const double dashHeight = 3, dashSpace = 2, startY = 0;
    final paint = Paint()
      ..color = BrandColors.crimson.withOpacity(0.35)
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

/// Maps group code/name to an image asset path.
/// Available files: CH.jpg, HO.png, HY.png, KA.png, MG.png, MI.jpg, MZ.png, NI.png, TO.png
String? _getGroupImagePath(String code, String name) {
  const Map<String, String> codeMap = {
    'CH': 'CH.jpg',
    'HO': 'HO.png',
    'HY': 'HY.png',
    'KA': 'KA.png',
    'KI': 'KA.png',
    'MG': 'MG.png',
    'MI': 'MI.jpg',
    'MZ': 'MZ.png',
    'NI': 'NI.png',
    'TO': 'TO.png',
  };

  // Try by exact code first
  if (code.isNotEmpty && codeMap.containsKey(code)) {
    return 'assets/imggroup/${codeMap[code]}';
  }

  // Try by first 2 chars of name
  final prefix = name.length >= 2 ? name.toUpperCase().substring(0, 2) : '';
  if (prefix.isNotEmpty && codeMap.containsKey(prefix)) {
    return 'assets/imggroup/${codeMap[prefix]}';
  }

  return null;
}
