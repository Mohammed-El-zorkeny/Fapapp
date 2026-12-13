import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../utils/app_colors.dart';
import '../services/api_service.dart';

class StoreReturnDeliveriesScreen extends StatefulWidget {
  const StoreReturnDeliveriesScreen({super.key});

  @override
  State<StoreReturnDeliveriesScreen> createState() =>
      _StoreReturnDeliveriesScreenState();
}

class _StoreReturnDeliveriesScreenState
    extends State<StoreReturnDeliveriesScreen> {
  final ApiService _apiService = ApiService();

  // Controllers
  final TextEditingController _searchInvoiceController = TextEditingController();
  final TextEditingController _itemCodeController = TextEditingController();
  final TextEditingController _qtyController = TextEditingController();

  // State Variables
  DateTime _selectedDate = DateTime.now();
  bool _isLoadingInvoices = false;
  bool _isLoadingItem = false;
  bool _isSavingDelivery = false;
  bool _isLoadingMyDeliveries = false;
  bool _isScanning = false;

  List<dynamic> _invoices = [];
  List<dynamic> _myDeliveries = [];
  Map<String, dynamic>? _selectedInvoice;
  Map<String, dynamic>? _itemDetails;

  String? _errorMessage;
  String _deliverySearchQuery = '';

  @override
  void initState() {
    super.initState();
    _fetchInvoices();
  }

  @override
  void dispose() {
    _searchInvoiceController.dispose();
    _itemCodeController.dispose();
    _qtyController.dispose();
    super.dispose();
  }

  String get _formattedDate => DateFormat('yyyy-MM-dd').format(_selectedDate);

  // API Calls
  Future<void> _fetchInvoices({String? autoNumber}) async {
    setState(() {
      _isLoadingInvoices = true;
      _errorMessage = null;
    });

    final response = await _apiService.getStoreReturnInvoices(
      date: _formattedDate,
      autoNumber: autoNumber ?? _searchInvoiceController.text,
    );

    if (mounted) {
      setState(() {
        _isLoadingInvoices = false;
        if (response['success']) {
          _invoices = response['data'] ?? [];
        } else {
          _errorMessage = response['message'] ?? 'خطأ في جلب فواتير المرتجعات';
        }
      });
    }
  }

  Future<void> _fetchMyDeliveries() async {
    if (_selectedInvoice == null) return;

    setState(() {
      _isLoadingMyDeliveries = true;
    });

    final response = await _apiService.getMyStoreReturnDeliveries(
      returnId: _selectedInvoice!['id'],
    );

    if (mounted) {
      setState(() {
        _isLoadingMyDeliveries = false;
        if (response['success']) {
          _myDeliveries = response['data'] ?? [];
        }
      });
    }
  }

  Future<void> _fetchItemDetails(String code) async {
    if (code.trim().isEmpty) return;

    FocusManager.instance.primaryFocus?.unfocus();

    setState(() {
      _isLoadingItem = true;
      _itemDetails = null;
      _qtyController.clear();
      _itemCodeController.text = code;
    });

    final response = await _apiService.getStoreReturnItemInfo(
      code.trim(),
      returnId: _selectedInvoice?['id'],
    );

    if (mounted) {
      setState(() {
        _isLoadingItem = false;
        if (response['success']) {
          _itemDetails = response['item'];
          _qtyController.clear(); // Keep quantity field empty by default
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                response['message'] ?? 'الصنف غير مسجل بالنظام',
                style: GoogleFonts.cairo(),
              ),
              backgroundColor: AppColors.error,
            ),
          );
        }
      });
    }
  }

  Future<void> _saveDelivery() async {
    if (_selectedInvoice == null || _itemDetails == null) return;

    final qtyStr = _qtyController.text.trim();
    final double qty = qtyStr.isEmpty ? 0.0 : (double.tryParse(qtyStr) ?? -1.0);
    if (qty < 0) {
      _showSnackBar('الرجاء إدخال كمية صحيحة', isError: true);
      return;
    }

    setState(() {
      _isSavingDelivery = true;
    });

    final response = await _apiService.receiveStoreReturnItem(
      returnId: _selectedInvoice!['id'],
      itemCode: _itemDetails!['itemCode'],
      qtyReceived: qty,
    );

    if (mounted) {
      setState(() {
        _isSavingDelivery = false;
      });

      if (response['success']) {
        _showSnackBar(response['message'] ?? 'تم تسجيل استلام المرتجع بنجاح');
        setState(() {
          _itemDetails = null;
          _itemCodeController.clear();
          _qtyController.clear();
        });
        _fetchMyDeliveries();
      } else {
        _showSnackBar(response['message'] ?? 'فشل في تسجيل استلام المرتجع', isError: true);
      }
    }
  }

  void _showEditQtyDialog(Map<String, dynamic> del) {
    final controller = TextEditingController(text: del['qtyReceived']?.toString() ?? '');
    showDialog(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            'تعديل الكمية المستلمة',
            style: GoogleFonts.cairo(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                del['itemNameAr'] ?? 'صنف بدون اسم',
                style: GoogleFonts.cairo(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.primary),
              ),
              Text(
                'كود الصنف: #${del['itemCode'] ?? '---'}',
                style: GoogleFonts.cairo(fontSize: 12, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 16),
              Text('الكمية المستلمة الجديدة:', style: GoogleFonts.cairo(fontSize: 13)),
              const SizedBox(height: 6),
              TextField(
                controller: controller,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.bold),
                decoration: InputDecoration(
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('إلغاء', style: GoogleFonts.cairo(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () async {
                final qtyStr = controller.text.trim();
                final double newQty = qtyStr.isEmpty ? 0.0 : (double.tryParse(qtyStr) ?? -1.0);
                if (newQty < 0) {
                  _showSnackBar('الرجاء إدخال كمية صحيحة', isError: true);
                  return;
                }
                Navigator.pop(dialogContext);

                setState(() => _isLoadingMyDeliveries = true);
                final res = await _apiService.receiveStoreReturnItem(
                  returnId: _selectedInvoice!['id'],
                  itemCode: del['itemCode'],
                  qtyReceived: newQty,
                );
                if (mounted) {
                  if (res['success']) {
                    _showSnackBar('تم تحديث الكمية المستلمة بنجاح');
                  } else {
                    _showSnackBar(res['message'] ?? 'فشل في تحديث الكمية', isError: true);
                  }
                  _fetchMyDeliveries();
                }
              },
              child: Text('حفظ والتحديث', style: GoogleFonts.cairo(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  void _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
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
        _selectedInvoice = null;
        _itemDetails = null;
        _myDeliveries = [];
      });
      _fetchInvoices();
    }
  }

  void _openScanner() {
    setState(() => _isScanning = true);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.black,
      builder: (context) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Stack(
          children: [
            MobileScanner(
              onDetect: (capture) {
                final barcodes = capture.barcodes;
                if (barcodes.isNotEmpty && _isScanning) {
                  final code = barcodes.first.rawValue;
                  if (code != null && code.isNotEmpty) {
                    setState(() => _isScanning = false);
                    Navigator.pop(context);
                    _fetchItemDetails(code);
                  }
                }
              },
            ),
            Positioned(
              top: 16,
              right: 16,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 30),
                onPressed: () => Navigator.pop(context),
              ),
            ),
            Align(
              alignment: Alignment.center,
              child: Container(
                width: 250,
                height: 250,
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.primary, width: 3),
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            )
          ],
        ),
      ),
    ).then((_) => setState(() => _isScanning = false));
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: GoogleFonts.cairo()),
        backgroundColor: isError ? AppColors.error : AppColors.success,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F9FA),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new,
                color: AppColors.textDark, size: 20),
            onPressed: () => Navigator.pop(context),
          ),
          centerTitle: true,
          title: Text(
            'استلام المرتجعات',
            style: GoogleFonts.cairo(
              color: AppColors.textDark,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
        ),
        body: RefreshIndicator(
          onRefresh: () async {
            await _fetchInvoices();
            if (_selectedInvoice != null) {
              await _fetchMyDeliveries();
            }
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Date Filter & Search Header ──
                _buildHeaderFilterCard(),
                const SizedBox(height: 16),

                // ── Invoices Section ──
                if (_selectedInvoice == null) ...[
                  _buildInvoicesListSection(),
                ] else ...[
                  _buildSelectedInvoiceBanner(),
                  const SizedBox(height: 16),
                  _buildScanAndItemSection(),
                  const SizedBox(height: 24),
                  // ── Received Items List for selected invoice ONLY ──
                  _buildMyDeliveriesSection(),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Header Date Filter Card ──
  Widget _buildHeaderFilterCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: AppColors.primary.withOpacity(0.2)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_today_rounded,
                            color: AppColors.primary, size: 20),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'تاريخ الفاتورة',
                              style: GoogleFonts.cairo(
                                fontSize: 10,
                                color: AppColors.textMedium,
                              ),
                            ),
                            Text(
                              _formattedDate,
                              style: GoogleFonts.cairo(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        const Icon(Icons.arrow_drop_down,
                            color: AppColors.primary),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              IconButton(
                onPressed: () {
                  _fetchInvoices();
                  if (_selectedInvoice != null) {
                    _fetchMyDeliveries();
                  }
                },
                icon: const Icon(Icons.refresh_rounded,
                    color: AppColors.primary, size: 28),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Search Invoice input
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF1F3F5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: TextField(
              controller: _searchInvoiceController,
              onSubmitted: (val) => _fetchInvoices(autoNumber: val),
              style: GoogleFonts.cairo(fontSize: 14),
              decoration: InputDecoration(
                hintText: 'ابحث برقم فاتورة المرتجع...',
                hintStyle: GoogleFonts.cairo(
                    color: AppColors.textLight, fontSize: 13),
                prefixIcon: const Icon(Icons.search_rounded,
                    color: AppColors.textMedium),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.arrow_forward_rounded,
                      color: AppColors.primary),
                  onPressed: () => _fetchInvoices(),
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                    vertical: 14, horizontal: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Invoices List Section ──
  Widget _buildInvoicesListSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'فواتير المرتجعات المتاحة (${_invoices.length})',
              style: GoogleFonts.cairo(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: AppColors.textDark,
              ),
            ),
            if (_isLoadingInvoices)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (_errorMessage != null)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(_errorMessage!,
                style: GoogleFonts.cairo(color: AppColors.error)),
          )
        else if (_invoices.isEmpty && !_isLoadingInvoices)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Icon(Icons.assignment_return_outlined,
                    size: 48, color: Colors.grey.shade400),
                const SizedBox(height: 12),
                Text(
                  'لا توجد فواتير مرتجعات لهذا التاريخ',
                  style: GoogleFonts.cairo(
                    fontSize: 14,
                    color: AppColors.textMedium,
                  ),
                ),
              ],
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _invoices.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final inv = _invoices[index];
              return _buildInvoiceCard(inv);
            },
          ),
      ],
    );
  }

  Widget _buildInvoiceCard(Map<String, dynamic> inv) {
    return InkWell(
      onTap: () {
        setState(() {
          _selectedInvoice = inv;
          _itemDetails = null;
          _itemCodeController.clear();
          _qtyController.clear();
        });
        _fetchMyDeliveries();
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 8,
              offset: const Offset(0, 3),
            )
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.assignment_return_rounded,
                  color: Colors.orange.shade800, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // اسم العميل
                  Text(
                    inv['customerName']?.toString() ?? 'عميل بدون اسم',
                    style: GoogleFonts.cairo(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textDark,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      // رقم الفاتورة
                      Text(
                        'رقم الفاتورة: #${inv['autoNumber'] ?? inv['id']}',
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 12),
                      // عدد الأصناف
                      Text(
                        'الأصناف: ${inv['itemsCount'] ?? 0}',
                        style: GoogleFonts.cairo(
                          fontSize: 11,
                          color: AppColors.textMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  // تاريخ الفاتورة
                  Text(
                    'التاريخ: ${inv['invDate'] ?? _formattedDate}',
                    style: GoogleFonts.cairo(
                      fontSize: 11,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded,
                size: 16, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  // ── Selected Invoice Banner ──
  Widget _buildSelectedInvoiceBanner() {
    final inv = _selectedInvoice!;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.orange.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.assignment_return_rounded,
              color: Colors.orange.shade800, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'الفاتورة المحددة: #${inv['autoNumber'] ?? inv['id']}',
                  style: GoogleFonts.cairo(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.orange.shade900,
                  ),
                ),
                Text(
                  'العميل: ${inv['customerName'] ?? '---'}',
                  style: GoogleFonts.cairo(
                    fontSize: 12,
                    color: Colors.orange.shade900,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: () {
              setState(() {
                _selectedInvoice = null;
                _itemDetails = null;
                _itemCodeController.clear();
                _qtyController.clear();
                _myDeliveries = [];
              });
            },
            icon: const Icon(Icons.swap_horiz_rounded, size: 18),
            label: Text('تغيير', style: GoogleFonts.cairo(fontSize: 12)),
            style: TextButton.styleFrom(
              foregroundColor: Colors.orange.shade900,
            ),
          ),
        ],
      ),
    );
  }

  // ── Scan & Item Receiving Section ──
  Widget _buildScanAndItemSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'استلام صنف مرتجع',
            style: GoogleFonts.cairo(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 12),

          // Code Search Input + QR Scanner
          Row(
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F3F5),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: TextField(
                    controller: _itemCodeController,
                    onSubmitted: (val) => _fetchItemDetails(val),
                    style: GoogleFonts.cairo(fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'امسح الباركود أو أدخل كود الصنف...',
                      hintStyle: GoogleFonts.cairo(
                          color: AppColors.textLight, fontSize: 13),
                      prefixIcon: const Icon(Icons.qr_code_rounded,
                          color: AppColors.textMedium),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.search_rounded,
                            color: AppColors.primary),
                        onPressed: () =>
                            _fetchItemDetails(_itemCodeController.text),
                      ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                          vertical: 14, horizontal: 16),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: IconButton(
                  icon: const Icon(Icons.qr_code_scanner_rounded,
                      color: Colors.white),
                  onPressed: _openScanner,
                ),
              ),
            ],
          ),

          if (_isLoadingItem) ...[
            const SizedBox(height: 20),
            const Center(child: CircularProgressIndicator()),
          ],

          if (_itemDetails != null && !_isLoadingItem) ...[
            const SizedBox(height: 16),
            _buildItemDetailsCard(),
          ],
        ],
      ),
    );
  }

  // ── Item Details Card (معلومات الصنف) ──
  Widget _buildItemDetailsCard() {
    final item = _itemDetails!;
    final returnQty = item['returnQty'] ?? 0;
    final returnReason = item['returnReason']?.toString();
    final notes = item['notes']?.toString();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header: Name + Side
          Row(
            children: [
              Expanded(
                child: Text(
                  item['nameAr'] ?? 'صنف بدون اسم',
                  style: GoogleFonts.cairo(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
              ),
              if (item['itemSide'] != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  decoration: BoxDecoration(
                    color: item['itemSide'].toString().toUpperCase() == 'L'
                        ? Colors.red.shade50
                        : Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    item['itemSide'].toString(),
                    style: GoogleFonts.cairo(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: item['itemSide'].toString().toUpperCase() == 'L'
                          ? Colors.red
                          : Colors.blue,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 12),

          // Details Rows
          _buildDetailRow('كود الصنف:', item['itemCode'] ?? '---'),
          _buildDetailRow('موقع التخزين الحالي:', item['locationName'] ?? 'غير محدد'),
          _buildDetailRow('كمية الفاتورة المرتجع:', '$returnQty قطعة'),
          if (returnReason != null && returnReason.isNotEmpty)
            _buildDetailRow('سبب المرتجع:', returnReason, isHighlight: true),
          if (notes != null && notes.isNotEmpty)
            _buildDetailRow('الملاحظات:', notes),

          const SizedBox(height: 16),

          // Received Quantity Input (EMPTY by default - ولا 0 ولا 1)
          Text(
            'الكمية المستلمة *',
            style: GoogleFonts.cairo(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.primary, width: 1.5),
            ),
            child: TextField(
              controller: _qtyController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              style: GoogleFonts.cairo(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
              ),
              decoration: InputDecoration(
                hintText: 'أدخل الكمية المستلمة',
                hintStyle: GoogleFonts.cairo(
                  fontSize: 14,
                  fontWeight: FontWeight.normal,
                  color: Colors.grey.shade400,
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 12),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Save Button
          SizedBox(
            height: 48,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
              ),
              onPressed: _isSavingDelivery ? null : _saveDelivery,
              icon: _isSavingDelivery
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.check_circle_outline_rounded,
                      color: Colors.white),
              label: Text(
                _isSavingDelivery ? 'جاري الحفظ...' : 'استلام الصنف',
                style: GoogleFonts.cairo(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value,
      {bool isHighlight = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: GoogleFonts.cairo(
              fontSize: 12,
              color: AppColors.textMedium,
            ),
          ),
          Text(
            value,
            style: GoogleFonts.cairo(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: isHighlight ? Colors.orange.shade900 : AppColors.textDark,
            ),
          ),
        ],
      ),
    );
  }

  // ── My Deliveries List (الأصناف المستلمة لهذه الفاتورة) ──
  Widget _buildMyDeliveriesSection() {
    final filtered = _deliverySearchQuery.isEmpty
        ? _myDeliveries
        : _myDeliveries.where((d) {
            final name = (d['itemNameAr'] ?? '').toString().toLowerCase();
            final code = (d['itemCode'] ?? '').toString().toLowerCase();
            return name.contains(_deliverySearchQuery.toLowerCase()) ||
                code.contains(_deliverySearchQuery.toLowerCase());
          }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'الأصناف المستلمة لهذا المرتجع (${filtered.length})',
              style: GoogleFonts.cairo(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: AppColors.textDark,
              ),
            ),
            if (_isLoadingMyDeliveries)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (_isLoadingMyDeliveries && _myDeliveries.isEmpty)
          const Center(child: CircularProgressIndicator())
        else if (filtered.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              'لم يتم استلام أي أصناف لهذا المرتجع بعد',
              style: GoogleFonts.cairo(
                  fontSize: 13, color: AppColors.textMedium),
              textAlign: TextAlign.center,
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: filtered.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final del = filtered[index];
              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.check_rounded,
                          color: Colors.green.shade700, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            del['itemNameAr'] ?? 'صنف بدون اسم',
                            style: GoogleFonts.cairo(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textDark,
                            ),
                          ),
                          Text(
                            '#${del['itemCode'] ?? '---'} | ${del['deliveryDate'] ?? ''}',
                            style: GoogleFonts.cairo(
                              fontSize: 11,
                              color: AppColors.textLight,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${del['qtyReceived']} قطعة',
                        style: GoogleFonts.cairo(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      icon: const Icon(Icons.edit_outlined,
                          color: AppColors.primary, size: 20),
                      tooltip: 'تعديل الكمية',
                      onPressed: () => _showEditQtyDialog(del),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}
