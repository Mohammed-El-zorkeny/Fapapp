import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../utils/app_colors.dart';
import '../services/api_service.dart';
import 'delivery_invoice_detail_screen.dart';

class DeliveryInvoicesListScreen extends StatefulWidget {
  const DeliveryInvoicesListScreen({super.key});

  @override
  State<DeliveryInvoicesListScreen> createState() => _DeliveryInvoicesListScreenState();
}

class _DeliveryInvoicesListScreenState extends State<DeliveryInvoicesListScreen>
    with SingleTickerProviderStateMixin {
  final ApiService _apiService = ApiService();
  final TextEditingController _searchController = TextEditingController();
  late final TabController _tabController;

  DateTime _selectedDate = DateTime.now();
  bool _isLoading = false;
  List<dynamic> _invoices = [];
  List<dynamic> _filteredInvoices = [];
  String? _errorMessage;

  // Tabs: 0 = waiting for review, 1 = still in preparation, 2 = review finished
  static const int _tabToReview = 0;
  static const int _tabInPrep = 1;
  static const int _tabDone = 2;

  int _n(dynamic inv, String key) => int.tryParse((inv[key] ?? 0).toString()) ?? 0;

  /// Items still being prepared in the warehouse.
  int _inPrep(dynamic inv) => _n(inv, 'inPrepCount');

  /// Reviewed = every item reviewed AND nothing left in preparation.
  bool _isDone(dynamic inv) {
    if (_inPrep(inv) > 0) return false;
    if ((inv['deliveryStatus'] ?? '').toString() == 'REVIEWED') return true;
    final int items = _n(inv, 'itemsCount');
    return items > 0 && _n(inv, 'reviewedCount') >= items;
  }

  /// Prepared items that still need a review.
  bool _needsReview(dynamic inv) => !_isDone(inv) && _n(inv, 'itemsCount') > _n(inv, 'reviewedCount');

  bool _inTab(dynamic inv, int tab) {
    switch (tab) {
      case _tabInPrep:
        return _inPrep(inv) > 0;
      case _tabDone:
        return _isDone(inv);
      default:
        return _needsReview(inv);
    }
  }

  int _tabCount(int tab) => _invoices.where((inv) => _inTab(inv, tab)).length;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) _filterInvoices();
    });
    _fetchInvoices();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchInvoices() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final response = await _apiService.getInvoicesByDate(deliveryDate: dateStr);

    if (mounted) {
      setState(() {
        _isLoading = false;
        if (response['success']) {
          _invoices = response['data'] ?? [];
          _filterInvoices();
        } else {
          _errorMessage = response['message'] ?? 'فشل في تحميل الفواتير';
        }
      });
    }
  }

  void _onSearchChanged() {
    _filterInvoices();
  }

  void _filterInvoices() {
    final query = _searchController.text.trim().toLowerCase();
    final int tab = _tabController.index;
    setState(() {
      _filteredInvoices = _invoices.where((inv) {
        if (!_inTab(inv, tab)) return false;
        if (query.isEmpty) return true;
        final autoNum = (inv['autoNumber'] ?? '').toString().toLowerCase();
        final custName = (inv['customerName'] ?? '').toString().toLowerCase();
        return autoNum.contains(query) || custName.contains(query);
      }).toList();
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
      _fetchInvoices();
    }
  }
  Color _getStatusColor(String? status) {
    switch (status) {
      case 'PREPARED':
        return Colors.green.shade800;
      case 'PENDING_ASSIGNMENT':
        return Colors.orange.shade800;
      case 'ASSIGNED':
        return Colors.blue.shade800;
      case 'OUT_FOR_DELIVERY':
        return Colors.purple.shade800;
      case 'DELIVERED_FULL':
        return Colors.green.shade800;
      case 'DELIVERED_PARTIAL':
        return Colors.teal.shade800;
      case 'REJECTED':
        return Colors.red.shade800;
      case 'RETURNED':
        return Colors.grey.shade800;
      default:
        return Colors.grey.shade800;
    }
  }

  Color _getStatusBgColor(String? status) {
    switch (status) {
      case 'PREPARED':
        return Colors.green.shade50;
      case 'PENDING_ASSIGNMENT':
        return Colors.orange.shade50;
      case 'ASSIGNED':
        return Colors.blue.shade50;
      case 'OUT_FOR_DELIVERY':
        return Colors.purple.shade50;
      case 'DELIVERED_FULL':
        return Colors.green.shade50;
      case 'DELIVERED_PARTIAL':
        return Colors.teal.shade50;
      case 'REJECTED':
        return Colors.red.shade50;
      case 'RETURNED':
        return Colors.grey.shade100;
      default:
        return Colors.grey.shade50;
    }
  }

  @override
  Widget build(BuildContext context) {
    final formattedDate = DateFormat('yyyy/MM/dd').format(_selectedDate);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        iconTheme: const IconThemeData(color: AppColors.textDark),
        title: Text(
          'مراجعة فواتير التسليم',
          style: GoogleFonts.cairo(
            color: AppColors.textDark,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SafeArea(
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            children: [
              // Header Filter Section
              Container(
                padding: const EdgeInsets.all(16),
                color: Colors.white,
                child: Column(
                  children: [
                    // Date Selector Row
                    InkWell(
                      onTap: _selectDate,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.05),
                          border: Border.all(color: AppColors.primary.withOpacity(0.2)),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.calendar_today_rounded, color: AppColors.primary),
                                const SizedBox(width: 12),
                                Text(
                                  'تاريخ التسليم: $formattedDate',
                                  style: GoogleFonts.cairo(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                            const Icon(Icons.arrow_drop_down, color: AppColors.primary),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Search Field
                    TextField(
                      controller: _searchController,
                      style: GoogleFonts.cairo(fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'ابحث برقم الفاتورة أو اسم العميل...',
                        hintStyle: GoogleFonts.cairo(color: AppColors.textLight, fontSize: 14),
                        prefixIcon: const Icon(Icons.search, color: AppColors.textLight),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, color: AppColors.textLight),
                                onPressed: () => _searchController.clear(),
                              )
                            : null,
                        filled: true,
                        fillColor: AppColors.background,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade200),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppColors.primary),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Tabs: to review | in preparation | reviewed
              Container(
                color: Colors.white,
                child: TabBar(
                  controller: _tabController,
                  labelColor: AppColors.primary,
                  unselectedLabelColor: AppColors.textLight,
                  indicatorColor: AppColors.primary,
                  labelStyle: GoogleFonts.cairo(fontWeight: FontWeight.bold, fontSize: 13),
                  unselectedLabelStyle: GoogleFonts.cairo(fontWeight: FontWeight.w600, fontSize: 13),
                  tabs: [
                    Tab(text: 'للمراجعة (${_tabCount(_tabToReview)})'),
                    Tab(text: 'قيد التجهيز (${_tabCount(_tabInPrep)})'),
                    Tab(text: 'تمت المراجعة (${_tabCount(_tabDone)})'),
                  ],
                ),
              ),

              // Invoices List
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _errorMessage != null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.error_outline_rounded, size: 60, color: Colors.red.shade700),
                                  const SizedBox(height: 16),
                                  Text(
                                    _errorMessage!,
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.cairo(fontSize: 16, color: Colors.red.shade900),
                                  ),
                                  const SizedBox(height: 16),
                                  ElevatedButton(
                                    onPressed: _fetchInvoices,
                                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                                    child: Text('إعادة المحاولة', style: GoogleFonts.cairo(color: Colors.white)),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : _filteredInvoices.isEmpty
                            ? Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.inventory_rounded, size: 60, color: Colors.grey.shade400),
                                    const SizedBox(height: 16),
                                    Text(
                                      _tabController.index == _tabInPrep
                                          ? 'لا توجد فواتير قيد التجهيز في هذا التاريخ'
                                          : _tabController.index == _tabDone
                                              ? 'لا توجد فواتير تمت مراجعتها في هذا التاريخ'
                                              : 'لا توجد فواتير للمراجعة في هذا التاريخ',
                                      style: GoogleFonts.cairo(fontSize: 16, color: AppColors.textLight),
                                    ),
                                  ],
                                ),
                              )
                            : RefreshIndicator(
                                onRefresh: _fetchInvoices,
                                child: ListView.builder(
                                  padding: const EdgeInsets.all(16),
                                  itemCount: _filteredInvoices.length,
                                  itemBuilder: (context, index) {
                                    final inv = _filteredInvoices[index];
                                    final String autoNum = inv['autoNumber'] ?? '';
                                    final String custName = inv['customerName'] ?? 'عميل غير معروف';
                                    final int itemsCount = _n(inv, 'itemsCount');
                                    final int inPrepCount = _inPrep(inv);
                                    final String status = inv['deliveryStatus'] ?? 'PENDING_ASSIGNMENT';
                                    final String statusAr = inv['deliveryStatusAr'] ?? 'قيد التعيين';
                                    final String? salesman = inv['salesmanName'];
                                    final String? driverName = inv['driverName'];
                                    final String? vehicleNumber = inv['vehicleNumber'];

                                    return InkWell(
                                      onTap: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) => DeliveryInvoiceDetailScreen(invoice: Map<String, dynamic>.from(inv)),
                                          ),
                                        ).then((value) {
                                          _fetchInvoices();
                                        });
                                      },
                                      child: Container(
                                        margin: const EdgeInsets.only(bottom: 12),
                                        padding: const EdgeInsets.all(16),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(16),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black.withOpacity(0.03),
                                              blurRadius: 10,
                                              offset: const Offset(0, 4),
                                            ),
                                          ],
                                          border: Border.all(color: Colors.grey.shade100),
                                        ),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                              children: [
                                                Text(
                                                  'فاتورة: $autoNum',
                                                  style: GoogleFonts.cairo(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 16,
                                                    color: AppColors.textDark,
                                                  ),
                                                ),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                  decoration: BoxDecoration(
                                                    color: _getStatusBgColor(status),
                                                    borderRadius: BorderRadius.circular(8),
                                                    border: Border.all(color: _getStatusColor(status).withOpacity(0.3)),
                                                  ),
                                                  child: Text(
                                                    statusAr,
                                                    style: GoogleFonts.cairo(
                                                      fontSize: 12,
                                                      fontWeight: FontWeight.bold,
                                                      color: _getStatusColor(status),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 8),
                                            Text(
                                              'العميل: $custName',
                                              style: GoogleFonts.cairo(
                                                fontSize: 14,
                                                color: AppColors.textDark.withOpacity(0.8),
                                              ),
                                            ),
                                            if (driverName != null && driverName.isNotEmpty) ...[
                                              const SizedBox(height: 4),
                                              Row(
                                                children: [
                                                  const Icon(Icons.local_shipping_outlined, size: 16, color: AppColors.primary),
                                                  const SizedBox(width: 6),
                                                  Text(
                                                    'السائق: $driverName (${vehicleNumber ?? ""})',
                                                    style: GoogleFonts.cairo(
                                                      fontSize: 13,
                                                      fontWeight: FontWeight.bold,
                                                      color: AppColors.primary,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                            if (inPrepCount > 0) ...[
                                              const SizedBox(height: 8),
                                              Container(
                                                width: double.infinity,
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                                decoration: BoxDecoration(
                                                  color: Colors.orange.shade50,
                                                  borderRadius: BorderRadius.circular(10),
                                                  border: Border.all(color: Colors.orange.shade300),
                                                ),
                                                child: Row(
                                                  children: [
                                                    Icon(Icons.hourglass_top_rounded, size: 18, color: Colors.orange.shade800),
                                                    const SizedBox(width: 8),
                                                    Expanded(
                                                      child: Text(
                                                        'قيد التجهيز في المخزن: $inPrepCount صنف',
                                                        style: GoogleFonts.cairo(
                                                          fontSize: 13,
                                                          fontWeight: FontWeight.bold,
                                                          color: Colors.orange.shade900,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                            const Divider(height: 20, thickness: 0.5),
                                            Row(
                                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                              children: [
                                                Row(
                                                  children: [
                                                    Icon(Icons.widgets_outlined, size: 18, color: Colors.grey.shade600),
                                                    const SizedBox(width: 6),
                                                    Text(
                                                      inPrepCount > 0 ? 'المجهز: $itemsCount' : 'عدد الأصناف: $itemsCount',
                                                      style: GoogleFonts.cairo(fontSize: 13, color: Colors.grey.shade700),
                                                    ),
                                                  ],
                                                ),
                                                if (salesman != null && salesman.isNotEmpty)
                                                  Row(
                                                    children: [
                                                      Icon(Icons.person_pin_circle_outlined, size: 18, color: AppColors.primary.withOpacity(0.7)),
                                                      const SizedBox(width: 6),
                                                      Text(
                                                        'المندوب: $salesman',
                                                        style: GoogleFonts.cairo(fontSize: 13, color: AppColors.primary, fontWeight: FontWeight.w600),
                                                      ),
                                                    ],
                                                  )
                                                else
                                                  Row(
                                                    children: [
                                                      const Icon(Icons.person_pin_circle_outlined, size: 18, color: Colors.red),
                                                      const SizedBox(width: 6),
                                                      Text(
                                                        'لم يتم تعيين مندوب',
                                                        style: GoogleFonts.cairo(fontSize: 13, color: Colors.red, fontWeight: FontWeight.w600),
                                                      ),
                                                    ],
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ).animate().fadeIn(duration: 200.ms).slideY(begin: 0.1, end: 0);
                                  },
                                ),
                              ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
