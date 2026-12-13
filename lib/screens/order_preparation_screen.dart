import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../utils/app_colors.dart';
import '../services/api_service.dart';

class OrderPreparationScreen extends StatefulWidget {
  const OrderPreparationScreen({super.key});

  @override
  State<OrderPreparationScreen> createState() => _OrderPreparationScreenState();
}

class _OrderPreparationScreenState extends State<OrderPreparationScreen>
    with SingleTickerProviderStateMixin {
  final ApiService _apiService = ApiService();
  final TextEditingController _searchController = TextEditingController();
  late TabController _tabController;

  DateTime _selectedDate = DateTime.now();
  bool _isLoading = false;
  List<dynamic> _invoices = [];
  List<dynamic> _filteredInvoices = [];
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        _fetchPreparationOrders();
      }
    });
    _fetchPreparationOrders();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchPreparationOrders() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final statusStr = _tabController.index == 0 ? 'PENDING' : 'PREPARED';
    final response = await _apiService.getPreparationInvoices(
      deliveryDate: dateStr,
      status: statusStr,
    );

    if (mounted) {
      setState(() {
        _isLoading = false;
        if (response['success'] == true) {
          _invoices = response['data'] ?? [];
          _filterInvoices();
        } else {
          _errorMessage = response['message'] ?? 'فشل في تحميل طلبات التجهيز';
        }
      });
    }
  }

  void _onSearchChanged() {
    _filterInvoices();
  }

  void _filterInvoices() {
    final query = _searchController.text.trim().toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredInvoices = List.from(_invoices);
      } else {
        _filteredInvoices = _invoices.where((inv) {
          final autoNum = (inv['autoNumber'] ?? '').toString().toLowerCase();
          final custName = (inv['customerName'] ?? '').toString().toLowerCase();
          final cartNum = (inv['cartNumber'] ?? '').toString().toLowerCase();
          return autoNum.contains(query) ||
              custName.contains(query) ||
              cartNum.contains(query);
        }).toList();
      }
    });
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.primary,
              onPrimary: Colors.white,
              onSurface: AppColors.textDark,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
      _fetchPreparationOrders();
    }
  }
  @override
  Widget build(BuildContext context) {
    final formattedDate = DateFormat('yyyy-MM-dd').format(_selectedDate);

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        centerTitle: true,
        title: Text(
          'تجهيز الطلبيات',
          style: GoogleFonts.cairo(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
            onPressed: _fetchPreparationOrders,
            tooltip: 'تحديث',
          ),
        ],
      ),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: Column(
          children: [
            // Header Bar with Date, Search & Tabs
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              decoration: const BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(24),
                  bottomRight: Radius.circular(24),
                ),
              ),
              child: Column(
                children: [
                  // Date Picker Button
                  InkWell(
                    onTap: _selectDate,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white.withOpacity(0.3)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.calendar_today_rounded, color: Colors.white, size: 18),
                              const SizedBox(width: 10),
                              Text(
                                'تاريخ التسليم: $formattedDate',
                                style: GoogleFonts.cairo(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          const Icon(Icons.arrow_drop_down_rounded, color: Colors.white, size: 24),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Search Field
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.06),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: TextField(
                      controller: _searchController,
                      style: GoogleFonts.cairo(fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'بحث برقم الفاتورة، العميل، أو رقم العربة...',
                        hintStyle: GoogleFonts.cairo(color: Colors.grey.shade500, fontSize: 13),
                        prefixIcon: const Icon(Icons.search_rounded, color: AppColors.primary),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear_rounded, color: Colors.grey),
                                onPressed: () {
                                  _searchController.clear();
                                },
                              )
                            : null,
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  // TabBar (قيد التجهيز / تم التجهيز)
                  TabBar(
                    controller: _tabController,
                    indicatorColor: Colors.amber,
                    indicatorWeight: 3.5,
                    labelColor: Colors.white,
                    unselectedLabelColor: Colors.white70,
                    labelStyle: GoogleFonts.cairo(fontWeight: FontWeight.bold, fontSize: 14),
                    unselectedLabelStyle: GoogleFonts.cairo(fontSize: 13),
                    tabs: const [
                      Tab(text: '⏳ قيد التجهيز'),
                      Tab(text: '✅ تم التجهيز'),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Invoices List Area
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: AppColors.primary),
                    )
                  : _errorMessage != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.error_outline_rounded, size: 56, color: Colors.red),
                                const SizedBox(height: 12),
                                Text(
                                  _errorMessage!,
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.cairo(color: Colors.red.shade800, fontSize: 14),
                                ),
                                const SizedBox(height: 16),
                                ElevatedButton(
                                  onPressed: _fetchPreparationOrders,
                                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                                  child: Text('إعادة المحاولة', style: GoogleFonts.cairo(color: Colors.white)),
                                ),
                              ],
                            ),
                          ),
                        )
                      : _filteredInvoices.isEmpty
                          ? _buildEmptyState()
                          : RefreshIndicator(
                              onRefresh: _fetchPreparationOrders,
                              color: AppColors.primary,
                              child: ListView.builder(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                itemCount: _filteredInvoices.length,
                                itemBuilder: (context, index) {
                                  final order = _filteredInvoices[index];
                                  return _buildOrderCard(order);
                                },
                              ),
                            ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final bool isPreparedTab = _tabController.index == 1;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isPreparedTab ? Colors.green.shade50 : AppColors.primary.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isPreparedTab ? Icons.check_circle_outline_rounded : Icons.shopping_cart_outlined,
                size: 56,
                color: isPreparedTab ? Colors.green.shade700 : AppColors.primary.withOpacity(0.7),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              isPreparedTab
                  ? 'لا توجد فواتير مجهزة في هذا التاريخ'
                  : 'لا توجد طلبات قيد التجهيز في هذا التاريخ',
              style: GoogleFonts.cairo(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isPreparedTab
                  ? 'الفواتير التي يتم إدخال رقم العربة وتأكيد تجهيزها ستظهر هنا'
                  : 'سيتم عرض الفواتير التي تحتاج إلى تجهيز وتسجيل رقم العربة هنا',
              textAlign: TextAlign.center,
              style: GoogleFonts.cairo(
                fontSize: 13,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderCard(Map<String, dynamic> order) {
    final bool isPreparedTab = _tabController.index == 1;
    final String autoNumber = order['autoNumber'] ?? '';
    final String customerName = order['customerName'] ?? 'عميل غير محدد';
    final int itemsCount = order['itemsCount'] ?? 0;
    final String? cartNumber = order['cartNumber'];

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => PreparationInvoiceDetailScreen(
              invoice: Map<String, dynamic>.from(order),
              isReadOnly: isPreparedTab,
            ),
          ),
        ).then((updated) {
          if (updated == true) {
            _fetchPreparationOrders();
          }
        });
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
          border: Border.all(
            color: isPreparedTab ? Colors.green.shade200 : Colors.grey.shade200,
            width: 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isPreparedTab ? Colors.green.shade50 : AppColors.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'فاتورة #$autoNumber',
                    style: GoogleFonts.cairo(
                      fontWeight: FontWeight.bold,
                      color: isPreparedTab ? Colors.green.shade800 : AppColors.primary,
                      fontSize: 13,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isPreparedTab ? Colors.green.shade100 : Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    isPreparedTab ? 'تم التجهيز ✅' : 'قيد التجهيز ⏳',
                    style: GoogleFonts.cairo(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: isPreparedTab ? Colors.green.shade900 : Colors.orange.shade900,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'العميل: $customerName',
              style: GoogleFonts.cairo(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textDark,
              ),
            ),
            const Divider(height: 20, thickness: 0.6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.inventory_2_outlined, size: 18, color: Colors.grey.shade600),
                    const SizedBox(width: 6),
                    Text(
                      'عدد الأصناف: $itemsCount',
                      style: GoogleFonts.cairo(fontSize: 13, color: Colors.grey.shade700),
                    ),
                  ],
                ),
                if (cartNumber != null && cartNumber.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.amber.shade300),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.shopping_cart_rounded, size: 15, color: Colors.amber.shade900),
                        const SizedBox(width: 4),
                        Text(
                          'عربة: $cartNumber',
                          style: GoogleFonts.cairo(
                            fontSize: 12,
                            color: Colors.amber.shade900,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Row(
                    children: [
                      Text(
                        isPreparedTab ? 'عرض التفاصيل' : 'تسجيل العربة والتجهيز',
                        style: GoogleFonts.cairo(
                          fontSize: 13,
                          color: isPreparedTab ? Colors.grey.shade700 : AppColors.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 14,
                        color: isPreparedTab ? Colors.grey.shade700 : AppColors.primary,
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// -------------------------------------------------------------
// Preparation Invoice Detail & Cart Number Entry Screen
// -------------------------------------------------------------
class PreparationInvoiceDetailScreen extends StatefulWidget {
  final Map<String, dynamic> invoice;
  final bool isReadOnly;
  const PreparationInvoiceDetailScreen({
    super.key,
    required this.invoice,
    this.isReadOnly = false,
  });

  @override
  State<PreparationInvoiceDetailScreen> createState() => _PreparationInvoiceDetailScreenState();
}

class _PreparationInvoiceDetailScreenState extends State<PreparationInvoiceDetailScreen> {
  final ApiService _apiService = ApiService();
  final TextEditingController _itemSearchController = TextEditingController();
  late TextEditingController _mainCartNumberController;

  bool _isLoadingItems = false;
  bool _isSubmitting = false;

  List<dynamic> _items = [];
  List<dynamic> _filteredItems = [];
  final Map<int, TextEditingController> _itemCartControllers = {};
  // Quantity physically placed on the cart, per invoice detail id
  final Map<int, TextEditingController> _itemQtyControllers = {};

  String _fmtQty(num? v) {
    if (v == null) return '';
    return v % 1 == 0 ? v.toInt().toString() : v.toString();
  }

  double? _parseQty(String text) {
    return double.tryParse(text.trim().replaceAll('٫', '.').replaceAll(',', '.'));
  }

  int _itemId(dynamic item) {
    final dynamic rawId = item['detailId'] ?? item['id'] ?? 0;
    return rawId is int ? rawId : (int.tryParse(rawId.toString()) ?? 0);
  }

  double _invoiceQty(dynamic item) => double.tryParse((item['qty'] ?? 0).toString()) ?? 0.0;

  // Item tabs: 0 = main (quantity not entered yet = null), 1 = done (qty equals the invoice),
  // 2 = shortage (a saved quantity below the invoice quantity, including an explicit 0)
  static const int _tabMain = 0;
  static const int _tabDone = 1;
  static const int _tabShortage = 2;
  int _itemsTab = _tabMain;

  /// Which tab an item belongs to, from its SAVED cart quantity (null = not handled yet).
  int _tabOf(dynamic item) {
    final dynamic saved = item['cartQty'];
    if (saved == null) return _tabMain;
    final double? q = double.tryParse(saved.toString());
    if (q == null) return _tabMain;
    return q >= _invoiceQty(item) ? _tabDone : _tabShortage;
  }

  List<dynamic> get _tabItems => _items.where((i) => _tabOf(i) == _itemsTab).toList();

  /// Natural order: letters first then numbers compared as numbers (K112-12 before K112-13,
  /// K9 before K10).
  int _naturalCompare(String a, String b) {
    final re = RegExp(r'(\d+|\D+)');
    final ta = re.allMatches(a.trim().toLowerCase()).map((m) => m.group(0)!).toList();
    final tb = re.allMatches(b.trim().toLowerCase()).map((m) => m.group(0)!).toList();
    for (int i = 0; i < ta.length && i < tb.length; i++) {
      final int? na = int.tryParse(ta[i]);
      final int? nb = int.tryParse(tb[i]);
      final int c = (na != null && nb != null) ? na.compareTo(nb) : ta[i].compareTo(tb[i]);
      if (c != 0) return c;
    }
    return ta.length.compareTo(tb.length);
  }

  int _compareItems(dynamic a, dynamic b) {
    final String la = (a['locationName'] ?? a['location'] ?? '').toString().trim();
    final String lb = (b['locationName'] ?? b['location'] ?? '').toString().trim();
    if (la.isEmpty != lb.isEmpty) return la.isEmpty ? 1 : -1; // items without a location last
    final int c = _naturalCompare(la, lb);
    if (c != 0) return c;
    return _naturalCompare((a['itemCode'] ?? '').toString(), (b['itemCode'] ?? '').toString());
  }

  Widget _buildItemsTab(int tab, String label, int count) {
    final bool isSelected = _itemsTab == tab;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          _itemsTab = tab;
          _selectedLocationSection = 'ALL';
          _filterItems();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primary : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: isSelected ? AppColors.primary : Colors.grey.shade300),
          ),
          child: Text(
            '$label ($count)',
            style: GoogleFonts.cairo(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: isSelected ? Colors.white : AppColors.textDark,
            ),
          ),
        ),
      ),
    );
  }

  /// Red: 0 / invalid / above the invoice qty, yellow: shortage, green: equal to the invoice qty.
  Color _qtyStatusColor(dynamic item, String text) {
    final double? q = _parseQty(text);
    final double max = _invoiceQty(item);
    if (q == null || q <= 0 || q > max) return Colors.red;
    if (q == max) return Colors.green;
    return Colors.amber;
  }

  /// Returns an error message when [qty] is not a valid cart quantity for [item], otherwise null.
  String? _cartQtyError(dynamic item, double? qty) {
    if (qty == null || qty < 0) return 'يرجى إدخال الكمية الموجودة على العربة (صفر أو أكثر)';
    final double max = _invoiceQty(item);
    if (qty > max) return 'الكمية على العربة (${_fmtQty(qty)}) أكبر من كمية الفاتورة (${_fmtQty(max)})';
    return null;
  }

  String _selectedLocationSection = 'ALL';

  String extractSectionCode(String location) {
    final loc = location.trim();
    if (loc.isEmpty) return '';

    // Direct check for main warehouse sector codes
    for (final code in ['222', '333', '444']) {
      if (loc.contains(code)) {
        return code;
      }
    }

    // 1. If location has hyphens, check the last part
    if (loc.contains('-')) {
      final parts = loc.split('-');
      final lastPart = parts.last.trim();
      final digitMatch = RegExp(r'\d{3}').firstMatch(lastPart);
      if (digitMatch != null) {
        return digitMatch.group(0)!;
      }
      if (lastPart.isNotEmpty) return lastPart;
    }

    // 2. Check if ends with 3 digits
    final endDigits = RegExp(r'(\d{3})$').firstMatch(loc);
    if (endDigits != null) {
      return endDigits.group(1)!;
    }

    // 3. Standalone 3-digit number
    final anyThreeDigits = RegExp(r'\b\d{3}\b').allMatches(loc);
    if (anyThreeDigits.isNotEmpty) {
      return anyThreeDigits.last.group(0)!;
    }

    return loc;
  }

  bool _itemMatchesSection(dynamic item, String targetSection) {
    if (targetSection == 'ALL') return true;
    final loc = (item['locationName'] ?? item['location'] ?? '').toString();
    final sec = extractSectionCode(loc);
    return sec == targetSection || loc.contains(targetSection);
  }

  List<String> get _availableSections {
    final Set<String> sections = {};
    for (var item in _tabItems) {
      final loc = (item['locationName'] ?? item['location'] ?? '').toString();
      final sec = extractSectionCode(loc);
      if (sec.isNotEmpty && sec != 'عام') {
        sections.add(sec);
      }
    }
    final list = sections.toList();
    list.sort();
    return list;
  }

  @override
  void initState() {
    super.initState();
    _mainCartNumberController = TextEditingController(
      text: widget.invoice['cartNumber'] ?? '',
    );
    _fetchItems();
    _itemSearchController.addListener(_filterItems);
  }

  @override
  void dispose() {
    _itemSearchController.dispose();
    _mainCartNumberController.dispose();
    for (var controller in _itemCartControllers.values) {
      controller.dispose();
    }
    for (var controller in _itemQtyControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _fetchItems() async {
    setState(() {
      _isLoadingItems = true;
    });

    final invoiceId = widget.invoice['id'];
    print('🚀 [OrderPreparation] Fetching items for invoiceId: $invoiceId');

    try {
      final response = await _apiService.getInvoiceDetails(invoiceId, forPreparation: true);
      print('📥 [OrderPreparation] getInvoiceDetails Response: $response');

      if (mounted) {
        setState(() {
          _isLoadingItems = false;
          if (response['success'] == true) {
            _items = response['data'] ?? [];
            for (var item in _items) {
              final dynamic rawId = item['detailId'] ?? item['id'] ?? 0;
              final int id = rawId is int ? rawId : (int.tryParse(rawId.toString()) ?? 0);
              final String itemCart = item['cartNumber'] ?? _mainCartNumberController.text;
              _itemCartControllers[id] = TextEditingController(text: itemCart);
              final dynamic savedQty = item['cartQty'];
              _itemQtyControllers[id] = TextEditingController(
                text: savedQty == null ? '' : _fmtQty(num.tryParse(savedQty.toString())),
              );
            }
            _filterItems();
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  response['message'] ?? 'فشل في جلب تفاصيل الفاتورة',
                  style: GoogleFonts.cairo(color: Colors.white),
                ),
                backgroundColor: Colors.red.shade700,
              ),
            );
          }
        });
      }
    } catch (e, stack) {
      print('❌ [OrderPreparation] Exception in _fetchItems: $e\n$stack');
      if (mounted) {
        setState(() {
          _isLoadingItems = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'حدث خطأ أثناء قراءة تفاصيل الفاتورة: $e',
              style: GoogleFonts.cairo(color: Colors.white),
            ),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    }
  }

  void _filterItems() {
    final query = _itemSearchController.text.trim().toLowerCase();
    setState(() {
      _filteredItems = _tabItems.where((item) {
        final code = (item['itemCode'] ?? '').toString().toLowerCase();
        final name = (item['itemNameAr'] ?? '').toString().toLowerCase();
        final loc = (item['locationName'] ?? item['location'] ?? '').toString();

        final bool matchesQuery = query.isEmpty ||
            code.contains(query) ||
            name.contains(query) ||
            loc.toLowerCase().contains(query);
        final bool matchesSection = _itemMatchesSection(item, _selectedLocationSection);

        return matchesQuery && matchesSection;
      }).toList()
        ..sort(_compareItems);
    });
  }

  void _applyMainCartToAllItems() {
    final mainCart = _mainCartNumberController.text.trim();
    if (mainCart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'برجاء إدخال رقم عربة التجهيز أولاً لتطبيقه',
            style: GoogleFonts.cairo(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          backgroundColor: Colors.orange.shade800,
        ),
      );
      return;
    }

    final targetItems = _selectedLocationSection == 'ALL'
        ? _items
        : _items.where((i) => _itemMatchesSection(i, _selectedLocationSection)).toList();

    setState(() {
      for (var item in targetItems) {
        final dynamic rawId = item['detailId'] ?? item['id'] ?? 0;
        final int id = rawId is int ? rawId : (int.tryParse(rawId.toString()) ?? 0);
        if (_itemCartControllers.containsKey(id)) {
          _itemCartControllers[id]!.text = mainCart;
        }
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _selectedLocationSection == 'ALL'
              ? 'تم تطبيق رقم العربة ($mainCart) على جميع أصناف الفاتورة'
              : 'تم تطبيق رقم العربة ($mainCart) على أصناف لوكيشن ($_selectedLocationSection) فقط',
          style: GoogleFonts.cairo(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.green.shade700,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _submitPreparation() async {
    if (widget.isReadOnly) return;
    final mainCart = _mainCartNumberController.text.trim();

    // Determine target items based on selected section tab
    final targetItems = _selectedLocationSection == 'ALL'
        ? _items
        : _items.where((i) => _itemMatchesSection(i, _selectedLocationSection)).toList();

    // An item is prepared only when it has a cart number AND the quantity placed on the cart.
    // Items without a quantity are left unprepared (they do not go to review).
    List<Map<String, dynamic>> itemsPayload = [];
    int skippedNoQty = 0;
    for (var item in targetItems) {
      final int itemId = _itemId(item);
      // The cart number comes from the invoice's main cart field (no per-item cart number)
      final String effectiveCart =
          mainCart.isNotEmpty ? mainCart : (item['cartNumber'] ?? '').toString().trim();
      if (effectiveCart.isEmpty) continue;

      final String qtyText = _itemQtyControllers[itemId]?.text.trim() ?? '';
      final double? cartQty = _parseQty(qtyText);
      // Empty = not handled yet. An explicit 0 is a real quantity (shortage) and is saved.
      if (qtyText.isEmpty) {
        skippedNoQty++;
        continue;
      }
      final String? qtyError = _cartQtyError(item, cartQty);
      if (qtyError != null) {
        final String code = (item['itemCode'] ?? '').toString();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'الصنف $code: $qtyError',
              style: GoogleFonts.cairo(color: Colors.white, fontWeight: FontWeight.bold),
            ),
            backgroundColor: Colors.red.shade700,
          ),
        );
        return;
      }

      itemsPayload.add({
        'id': itemId,
        'cartNumber': effectiveCart,
        'cartQty': cartQty,
      });
    }

    if (itemsPayload.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'برجاء إدخال رقم العربة والكمية التي على العربة لصنف واحد على الأقل',
            style: GoogleFonts.cairo(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          backgroundColor: Colors.red.shade700,
        ),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    final invoiceId = widget.invoice['id'];
    final String effectiveMasterCart = mainCart.isNotEmpty 
        ? mainCart 
        : (itemsPayload.isNotEmpty ? itemsPayload.first['cartNumber'] : '');

    final result = await _apiService.completeOrderPreparation(
      invoiceId: invoiceId,
      cartNumber: effectiveMasterCart,
      items: itemsPayload,
    );

    if (mounted) {
      setState(() {
        _isSubmitting = false;
      });

      if (result['success'] == true) {
        for (var p in itemsPayload) {
          final int id = p['id'];
          for (var it in _items) {
            final dynamic rawId = it['detailId'] ?? it['id'] ?? 0;
            final int itId = rawId is int ? rawId : (int.tryParse(rawId.toString()) ?? 0);
            if (itId == id) {
              it['cartNumber'] = p['cartNumber'];
              it['cartQty'] = p['cartQty'];
            }
          }
        }

        final String skippedNote =
            skippedNoQty > 0 ? ' (لم يتم تجهيز $skippedNoQty صنف لعدم إدخال الكمية)' : '';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              (_selectedLocationSection == 'ALL'
                      ? 'تم تأكيد تجهيز ${itemsPayload.length} صنف بنجاح'
                      : 'تم تأكيد تجهيز لوكيشن ($_selectedLocationSection) بنجاح') +
                  skippedNote,
              style: GoogleFonts.cairo(color: Colors.white, fontWeight: FontWeight.bold),
            ),
            backgroundColor: Colors.green.shade700,
          ),
        );

        final bool allPrepared = _items.every((it) {
          final c = (it['cartNumber'] ?? '').toString().trim();
          return c.isNotEmpty;
        });

        if (allPrepared) {
          Navigator.pop(context, true);
        } else {
          _filterItems(); // saved items move to the "done" / "shortage" tab
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result['message'] ?? 'حدث خطأ أثناء التجهيز',
              style: GoogleFonts.cairo(color: Colors.white),
            ),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final String autoNumber = widget.invoice['autoNumber'] ?? '';
    final String customerName = widget.invoice['customerName'] ?? 'عميل غير محدد';
    final String deliveryDate = widget.invoice['deliveryDate'] ?? '';

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        centerTitle: true,
        title: Text(
          'تفاصيل التجهيز #$autoNumber',
          style: GoogleFonts.cairo(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: Column(
          children: [
            // Top Read-Only Banner if applicable
            if (widget.isReadOnly)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                color: Colors.green.shade700,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.check_circle_rounded, color: Colors.white, size: 16),
                    const SizedBox(width: 6),
                    Text(
                      'هذه الفاتورة مجهزة ومسجلة على العربة (وضع العرض فقط)',
                      style: GoogleFonts.cairo(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),

            // Header Container: Customer Info & Cart Number Input
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(24),
                  bottomRight: Radius.circular(24),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Invoice Header Info
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'العميل: $customerName',
                          style: GoogleFonts.cairo(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      if (deliveryDate.isNotEmpty)
                        Text(
                          'تاريخ التسليم: $deliveryDate',
                          style: GoogleFonts.cairo(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Cart Number Main Input Field
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.08),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.shopping_cart_rounded, color: AppColors.primary, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              'تطبيق رقم عربة سريع (على التاب الحالي)',
                              style: GoogleFonts.cairo(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: AppColors.textDark,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _mainCartNumberController,
                                readOnly: widget.isReadOnly,
                                style: GoogleFonts.cairo(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: AppColors.primary,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'أدخل رقم العربة لتطبيقه على التاب الحالي...',
                                  hintStyle: GoogleFonts.cairo(color: Colors.grey.shade400, fontSize: 13),
                                  filled: true,
                                  fillColor: const Color(0xFFF8F9FA),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(color: Colors.grey.shade300),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                ),
                              ),
                            ),
                            if (!widget.isReadOnly) ...[
                              const SizedBox(width: 8),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.amber.shade700,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                ),
                                onPressed: _applyMainCartToAllItems,
                                icon: const Icon(Icons.copy_all_rounded, size: 16),
                                label: Text(
                                  'تطبيق للكل',
                                  style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Item Search Box
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: TextField(
                  controller: _itemSearchController,
                  style: GoogleFonts.cairo(fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'ابحث في أصناف الفاتورة...',
                    hintStyle: GoogleFonts.cairo(color: Colors.grey.shade500, fontSize: 13),
                    prefixIcon: const Icon(Icons.search, color: AppColors.primary),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 8),

            // Item tabs: main | done | shortage
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _buildItemsTab(_tabMain, 'الأساسية', _items.where((i) => _tabOf(i) == _tabMain).length),
                  const SizedBox(width: 8),
                  _buildItemsTab(_tabDone, 'تم الانتهاء', _items.where((i) => _tabOf(i) == _tabDone).length),
                  const SizedBox(width: 8),
                  _buildItemsTab(_tabShortage, 'أصناف ناقصة', _items.where((i) => _tabOf(i) == _tabShortage).length),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Location Section Filter Chips Row
            if (_tabItems.isNotEmpty && _availableSections.isNotEmpty)
              Container(
                height: 38,
                margin: const EdgeInsets.symmetric(horizontal: 16),
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _buildSectionChip('ALL', 'الكل (${_tabItems.length})'),
                    ..._availableSections.map((sec) {
                      final count = _tabItems.where((i) => _itemMatchesSection(i, sec)).length;
                      return _buildSectionChip(sec, 'لوكيشن $sec ($count)');
                    }),
                  ],
                ),
              ),

            const SizedBox(height: 10),

            // Items List
            Expanded(
              child: _isLoadingItems
                  ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                  : _filteredItems.isEmpty
                      ? Center(
                          child: Text(
                            _itemsTab == _tabDone
                                ? 'لا توجد أصناف تم الانتهاء منها بعد'
                                : _itemsTab == _tabShortage
                                    ? 'لا توجد أصناف ناقصة'
                                    : 'لا توجد أصناف بانتظار التجهيز',
                            style: GoogleFonts.cairo(color: Colors.grey.shade600),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: _filteredItems.length,
                          itemBuilder: (context, index) {
                            final item = _filteredItems[index];
                            return _buildItemCard(item);
                          },
                        ),
            ),

            // Bottom Action Bar
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 10,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: widget.isReadOnly
                  ? Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.green.shade300),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.check_circle_rounded, color: Colors.green, size: 22),
                          const SizedBox(width: 8),
                          Text(
                            'الفاتورة مجهزة ومسجلة على العربة',
                            style: GoogleFonts.cairo(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: Colors.green.shade900,
                            ),
                          ),
                        ],
                      ),
                    )
                  : SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _isSubmitting ? null : _submitPreparation,
                        child: _isSubmitting
                            ? const CircularProgressIndicator(color: Colors.white)
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.task_alt_rounded, color: Colors.white),
                                  const SizedBox(width: 8),
                                  Text(
                                    _selectedLocationSection == 'ALL'
                                        ? 'تم تجهيز الفاتورة بالكامل وتأكيد العربة'
                                        : 'تأكيد تجهيز لوكيشن ($_selectedLocationSection) وإرساله للمراجعة',
                                    style: GoogleFonts.cairo(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionChip(String code, String label) {
    final bool isSelected = _selectedLocationSection == code;
    return Padding(
      padding: const EdgeInsets.only(left: 8.0),
      child: ChoiceChip(
        label: Text(
          label,
          style: GoogleFonts.cairo(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            color: isSelected ? Colors.white : AppColors.textDark,
          ),
        ),
        selected: isSelected,
        selectedColor: AppColors.primary,
        backgroundColor: Colors.white,
        elevation: isSelected ? 2 : 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: isSelected ? AppColors.primary : Colors.grey.shade300,
          ),
        ),
        onSelected: (bool selected) {
          if (selected) {
            setState(() {
              _selectedLocationSection = code;
              _filterItems();
            });
          }
        },
      ),
    );
  }

  Future<void> _saveSingleItemCart(int itemId, String cartNum, String qtyText) async {
    final cleanCart = cartNum.trim();
    if (cleanCart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'يرجى إدخال رقم العربة في خانة العربة الرئيسية أولاً',
            style: GoogleFonts.cairo(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          backgroundColor: Colors.orange.shade800,
        ),
      );
      return;
    }

    final item = _items.firstWhere((it) => _itemId(it) == itemId, orElse: () => null);
    final double? cartQty = _parseQty(qtyText);
    final String? qtyError = _cartQtyError(item, cartQty);
    if (qtyError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            qtyError,
            style: GoogleFonts.cairo(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          backgroundColor: Colors.orange.shade800,
        ),
      );
      return;
    }

    final invoiceId = widget.invoice['id'];
    final result = await _apiService.completeOrderPreparation(
      invoiceId: invoiceId,
      cartNumber: cleanCart,
      items: [
        {
          'id': itemId,
          'cartNumber': cleanCart,
          'cartQty': cartQty,
        }
      ],
    );

    if (mounted) {
      if (result['success'] == true) {
        for (var it in _items) {
          final dynamic rawId = it['detailId'] ?? it['id'] ?? 0;
          final int itId = rawId is int ? rawId : (int.tryParse(rawId.toString()) ?? 0);
          if (itId == itemId) {
            it['cartNumber'] = cleanCart;
            it['cartQty'] = cartQty;
          }
        }
        _filterItems(); // the item moves to the "done" / "shortage" tab
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'تم حفظ الصنف على العربة ($cleanCart) بنجاح',
              style: GoogleFonts.cairo(color: Colors.white, fontWeight: FontWeight.bold),
            ),
            backgroundColor: Colors.green.shade700,
            duration: const Duration(seconds: 2),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result['message'] ?? 'حدث خطأ أثناء حفظ عربة الصنف',
              style: GoogleFonts.cairo(color: Colors.white),
            ),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    }
  }

  Widget _buildItemCard(Map<String, dynamic> item) {
    final dynamic rawId = item['detailId'] ?? item['id'] ?? 0;
    final int itemId = rawId is int ? rawId : (int.tryParse(rawId.toString()) ?? 0);
    final String code = item['itemCode'] ?? '';
    final String name = item['itemNameAr'] ?? item['name'] ?? '';
    final String side = item['itemSide'] ?? '';
    final String location = item['locationName'] ?? '';
    final String carName = (item['carName'] ?? item['carModel'] ?? item['groupName'] ?? '').toString();
    final num qty = item['qty'] ?? 0;

    final TextEditingController itemQtyController = _itemQtyControllers.putIfAbsent(
      itemId,
      () => TextEditingController(text: _fmtQty(num.tryParse((item['cartQty'] ?? '').toString()))),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // The item code is the first thing the preparer looks for: large and high contrast
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'كود: $code',
                  style: GoogleFonts.cairo(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: Colors.white,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'الكمية: $qty',
                  style: GoogleFonts.cairo(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: Colors.blue.shade900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            name,
            style: GoogleFonts.cairo(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppColors.textDark,
            ),
          ),
          if (side.isNotEmpty || location.isNotEmpty || carName.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                if (carName.isNotEmpty) ...[
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.directions_car_filled_rounded, size: 14, color: Colors.indigo),
                      const SizedBox(width: 4),
                      Text(
                        'العربية: $carName',
                        style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.indigo.shade900),
                      ),
                    ],
                  ),
                ],
                if (side.isNotEmpty) ...[
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.directions_rounded, size: 14, color: Colors.grey.shade600),
                      const SizedBox(width: 4),
                      Text(
                        'الاتجاه: $side',
                        style: GoogleFonts.cairo(fontSize: 12, color: Colors.grey.shade700),
                      ),
                    ],
                  ),
                ],
                if (location.isNotEmpty) ...[
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.location_on_outlined, size: 14, color: Colors.grey.shade600),
                      const SizedBox(width: 4),
                      Text(
                        'الموقع: $location',
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.blue.shade900,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ],
          const SizedBox(height: 8),
          const Divider(height: 12, thickness: 0.5),
          // Quantity placed on the cart comes first: red = 0 / invalid, yellow = shortage, green = equal
          Row(
            children: [
              const Icon(Icons.inventory_2_outlined, size: 16, color: Colors.teal),
              const SizedBox(width: 6),
              Text(
                'الكمية على العربة:',
                style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey.shade700),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 90,
                height: 36,
                child: Builder(builder: (_) {
                  final Color qtyColor = _qtyStatusColor(item, itemQtyController.text);
                  return TextField(
                    controller: itemQtyController,
                    readOnly: widget.isReadOnly,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    textAlign: TextAlign.center,
                    inputFormatters: [_MaxQtyFormatter(_invoiceQty(item))],
                    onChanged: (_) => setState(() {}),
                    style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.black87),
                    decoration: InputDecoration(
                      hintText: '0',
                      hintStyle: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.grey.shade500),
                      filled: true,
                      fillColor: qtyColor.withOpacity(0.25),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: qtyColor, width: 1.5),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: qtyColor, width: 1.5),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    ),
                  );
                }),
              ),
              const SizedBox(width: 8),
              Text(
                'من $qty',
                style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.blue.shade900),
              ),
              const Spacer(),
              if (!widget.isReadOnly)
                SizedBox(
                  height: 36,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade700,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      elevation: 0,
                    ),
                    onPressed: () => _saveSingleItemCart(
                      itemId,
                      _mainCartNumberController.text,
                      itemQtyController.text,
                    ),
                    icon: const Icon(Icons.check_rounded, color: Colors.white, size: 16),
                    label: Text(
                      'حفظ',
                      style: GoogleFonts.cairo(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Digits with one optional decimal point; rejects any edit that would make the value
/// larger than [max] (the invoice quantity), so a bigger quantity can never be typed.
class _MaxQtyFormatter extends TextInputFormatter {
  final double max;
  _MaxQtyFormatter(this.max);

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = newValue.text.replaceAll('٫', '.').replaceAll(',', '.');
    if (text.isEmpty) return newValue;
    if (!RegExp(r'^\d*\.?\d{0,4}$').hasMatch(text)) return oldValue;
    final value = double.tryParse(text);
    if (value != null && value > max) return oldValue;
    return newValue;
  }
}
