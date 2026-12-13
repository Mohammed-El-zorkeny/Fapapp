import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../utils/auth_theme.dart';
import '../widgets/brand_widgets.dart';
import '../services/api_service.dart';
import '../utils/user_session.dart';
import 'invoice_details_screen.dart';

class InvoicesScreen extends StatefulWidget {
  const InvoicesScreen({super.key});

  @override
  State<InvoicesScreen> createState() => _InvoicesScreenState();
}

class _InvoicesScreenState extends State<InvoicesScreen> {
  final ApiService _apiService = ApiService();
  List<dynamic> _invoices = [];
  bool _isLoading = true;
  String? _errorMessage;

  // Search Filters
  DateTime _startDate = DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime _endDate = DateTime(DateTime.now().year, DateTime.now().month + 1, 0);
  String _dateType = 'INVOICE'; // Default: تاريخ الفاتورة

  @override
  void initState() {
    super.initState();
    _loadInvoices();
  }

  Future<void> _loadInvoices() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final String formattedStart =
          "${_startDate.day.toString().padLeft(2, '0')}-${_startDate.month.toString().padLeft(2, '0')}-${_startDate.year}";
      final String formattedEnd =
          "${_endDate.day.toString().padLeft(2, '0')}-${_endDate.month.toString().padLeft(2, '0')}-${_endDate.year}";

      final result = await _apiService.getMyInvoices(
        dateType: _dateType,
        startDate: formattedStart,
        endDate: formattedEnd,
      );

      if (mounted) {
        setState(() {
          _isLoading = false;
          if (result['success']) {
            _invoices = result['data'] ?? [];
          } else {
            _errorMessage = result['message'];
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'حدث خطأ: $e';
        });
      }
    }
  }

  String _formatDate(DateTime date) {
    return "${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}";
  }

  void _openSearchSheet() {
    DateTime tempStartDate = _startDate;
    DateTime tempEndDate = _endDate;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            Future<void> pick(bool start) async {
              final picked = await showDatePicker(
                context: context,
                initialDate: start ? tempStartDate : tempEndDate,
                firstDate: DateTime(2020),
                lastDate: DateTime(DateTime.now().year + 1),
                locale: const Locale('ar'),
              );
              if (picked != null) setSheetState(() => start ? tempStartDate = picked : tempEndDate = picked);
            }

            return Container(
              padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.of(context).padding.bottom + 20),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(color: const Color(0xFFE5DEDF), borderRadius: BorderRadius.circular(4)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text('الفترة الزمنية', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: BrandColors.ink)),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(child: _buildSheetDatePicker(label: 'من تاريخ', value: tempStartDate, onTap: () => pick(true))),
                        const SizedBox(width: 8),
                        Expanded(child: _buildSheetDatePicker(label: 'إلى تاريخ', value: tempEndDate, onTap: () => pick(false))),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: BrandButton(
                            'عرض الفواتير',
                            icon: Icons.search_rounded,
                            onTap: () {
                              setState(() {
                                _startDate = tempStartDate;
                                _endDate = tempEndDate;
                              });
                              Navigator.pop(context);
                              _loadInvoices();
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        BrandTile(
                          size: 52,
                          onTap: () => setSheetState(() {
                            tempStartDate = DateTime(DateTime.now().year, DateTime.now().month, 1);
                            tempEndDate = DateTime(DateTime.now().year, DateTime.now().month + 1, 0);
                          }),
                          child: Icon(Icons.refresh_rounded, color: BrandColors.ink60),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSheetDatePicker({required String label, required DateTime value, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(color: BrandColors.background, borderRadius: BorderRadius.circular(16)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 11, color: BrandColors.ink60)),
            const SizedBox(height: 2),
            Row(
              children: [
                const Icon(Icons.event_outlined, size: 16, color: BrandColors.crimson),
                const SizedBox(width: 6),
                Text(_formatDate(value), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: BrandColors.ink)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _setDateType(String type) {
    if (type == _dateType) return;
    setState(() => _dateType = type);
    _loadInvoices();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BrandColors.background,
      body: SafeArea(
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            children: [
              BrandHeader(
                title: 'فواتيري',
                subtitle: _isLoading ? null : '${_invoices.length} فاتورة',
                actions: [
                  BrandTile(
                    onTap: _openSearchSheet,
                    child: const Icon(Icons.event_outlined, color: BrandColors.crimson, size: 22),
                  ),
                ],
              ),
              BrandTabs(
                labels: const ['تاريخ الفاتورة', 'تاريخ التسليم'],
                index: _dateType == 'INVOICE' ? 0 : 1,
                onTap: (i) => _setDateType(i == 0 ? 'INVOICE' : 'DELIVERY'),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: BrandCard(
                  onTap: _openSearchSheet,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      const Icon(Icons.event_outlined, size: 18, color: BrandColors.crimson),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('${_formatDate(_startDate)} – ${_formatDate(_endDate)}',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: BrandColors.ink)),
                      ),
                      const Text('تغيير', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: BrandColors.crimson)),
                    ],
                  ),
                ),
              ),
              Expanded(child: _buildBody()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) return const BrandLoadingList(count: 5, height: 76);

    if (_errorMessage != null) {
      return BrandEmpty(
        icon: Icons.error_outline_rounded,
        title: 'تعذّر تحميل الفواتير',
        subtitle: _errorMessage,
        actionText: 'إعادة المحاولة',
        onAction: _loadInvoices,
      );
    }

    if (_invoices.isEmpty) {
      return BrandEmpty(
        icon: Icons.receipt_long_outlined,
        title: 'لا توجد فواتير',
        subtitle: 'جرّب تغيير الفترة الزمنية',
        actionText: 'تغيير الفترة',
        onAction: _openSearchSheet,
      );
    }

    return RefreshIndicator(
      onRefresh: _loadInvoices,
      color: BrandColors.crimson,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        itemCount: _invoices.length,
        separatorBuilder: (context, index) => const SizedBox(height: 10),
        itemBuilder: (context, index) => _buildInvoiceCard(_invoices[index])
            .animate()
            .fadeIn(delay: (index * 40).ms, duration: 250.ms),
      ),
    );
  }

  Widget _buildInvoiceCard(Map<String, dynamic> invoice) {
    final invoiceId = invoice['invoiceId'];
    final String invoiceNumber = (invoice['invoiceNumber'] ?? '---').toString();
    final String invoiceDate = (invoice['invoiceDate'] ?? '---').toString();
    final deliveryDate = invoice['deliveryDate'];
    final bool noDelivery = deliveryDate == null || deliveryDate.toString().isEmpty;
    final num total = num.tryParse('${invoice['invoiceTotal'] ?? 0}') ?? 0;
    final String itemsCount = (invoice['itemsCount'] ?? '0').toString();

    return BrandCard(
      padding: const EdgeInsets.all(14),
      onTap: invoiceId == null
          ? null
          : () => Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => InvoiceDetailsScreen(invoiceId: invoiceId, orderId: invoice['orderId'])),
              ),
      child: Row(
        children: [
          const BrandIconBox(Icons.receipt_long_outlined),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(invoiceNumber, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: BrandColors.ink)),
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: '$invoiceDate · '),
                    noDelivery
                        ? const TextSpan(text: 'لم يتم تأكيد التسليم', style: TextStyle(color: BrandColors.crimson, fontWeight: FontWeight.w700))
                        : TextSpan(text: 'التسليم $deliveryDate'),
                  ]),
                  style: TextStyle(fontSize: 11.5, color: BrandColors.ink60),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (UserSession.instance.canViewPrices)
                Text(brandMoney(total), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: BrandColors.ink)),
              Text(UserSession.instance.canViewPrices ? 'ج.م · $itemsCount صنف' : '$itemsCount صنف',
                  style: TextStyle(fontSize: 11, color: BrandColors.ink60)),
            ],
          ),
        ],
      ),
    );
  }
}