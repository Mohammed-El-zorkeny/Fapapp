import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:url_launcher/url_launcher.dart';
import '../utils/pdf_downloader_mobile.dart'
    if (dart.library.html) '../utils/pdf_downloader_web.dart' as downloader;
import '../utils/auth_theme.dart';
import '../widgets/brand_widgets.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';
import 'secure_pdf_viewer.dart';
import 'order_tracking_screen.dart';
import '../utils/user_session.dart';

class InvoiceDetailsScreen extends StatefulWidget {
  final int invoiceId;
  final int? orderId;

  const InvoiceDetailsScreen({super.key, required this.invoiceId, this.orderId});

  @override
  State<InvoiceDetailsScreen> createState() => _InvoiceDetailsScreenState();
}

class _InvoiceDetailsScreenState extends State<InvoiceDetailsScreen> {
  final ApiService _apiService = ApiService();
  Map<String, dynamic>? _invoiceDetails;
  bool _isLoading = true;
  String? _errorMessage;

  // Search
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadInvoiceDetails();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadInvoiceDetails() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await _apiService.getViewInvoiceDetails(widget.invoiceId);
      if (mounted) {
        setState(() {
          _isLoading = false;
          if (result['success']) {
            if (result['data'] != null &&
                result['data']['invoices'] != null &&
                (result['data']['invoices'] as List).isNotEmpty) {
              _invoiceDetails = result['data']['invoices'][0];
            } else {
              _errorMessage = 'لم يتم العثور على التفاصيل';
            }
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

  List<dynamic> get _filteredItems {
    final items = _invoiceDetails?['items'] as List<dynamic>? ?? [];
    if (_searchQuery.isEmpty) return items;
    return items.where((item) {
      final name = (item['itemName'] ?? '').toString().toLowerCase();
      final code = (item['itemCode'] ?? '').toString().toLowerCase();
      final query = _searchQuery.toLowerCase();
      return name.contains(query) || code.contains(query);
    }).toList();
  }

  Future<void> _openPdf() async {
    if (_invoiceDetails == null || _invoiceDetails!['urlPdf'] == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('رابط الملف غير متوفر')),
      );
      return;
    }
    
    final String url = _invoiceDetails!['urlPdf'];
    final String invoiceNumber = _invoiceDetails!['invoiceNumber']?.toString() ?? 'فاتورة';

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SecurePdfViewer(
          title: 'فاتورة رقم $invoiceNumber',
          filePath: url,
        ),
      ),
    );
  }

  Future<void> _downloadPdf() async {
    if (_invoiceDetails == null || _invoiceDetails!['urlPdf'] == null) return;
    final String url = _invoiceDetails!['urlPdf'];
    final String invoiceNumber = _invoiceDetails!['invoiceNumber']?.toString() ?? 'invoice';

    // On web, open PDF in new tab instead of downloading
    if (kIsWeb) {
      try {
        final uri = Uri.parse(url);
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('حدث خطأ أثناء فتح الملف: $e')),
          );
        }
      }
      return;
    }

    setState(() => _isLoading = true);
    
    try {
      final token = await StorageService().getToken();
      final savePath = await downloader.downloadPdfToLocal(
        url: url,
        invoiceNumber: invoiceNumber,
        token: token,
      );

      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.green,
            content: Text('تم تحميل الفاتورة بنجاح في: $savePath'),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('حدث خطأ أثناء التحميل: $e')),
        );
      }
    }
  }

  Future<void> _callPhone() async {
    final String phoneNumber = '01002841600';
    final Uri callUri = Uri(scheme: 'tel', path: phoneNumber);
    try {
      if (await canLaunchUrl(callUri)) {
        await launchUrl(callUri);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('لا يمكن فتح تطبيق الاتصال')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('حدث خطأ أثناء محاولة الاتصال')),
        );
      }
    }
  }

  void _confirmDownload() {
    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('تحميل الفاتورة', style: TextStyle(fontWeight: FontWeight.w800)),
          content: const Text('هل تريد تحميل ملف الفاتورة على جهازك؟'),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(), child: Text('إلغاء', style: TextStyle(color: BrandColors.ink60))),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _downloadPdf();
              },
              child: const Text('تحميل', style: TextStyle(color: BrandColors.crimson, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String number = (_invoiceDetails?['invoiceNumber'] ?? '').toString();
    return Scaffold(
      backgroundColor: BrandColors.background,
      body: SafeArea(
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            children: [
              BrandHeader(
                title: number.isEmpty ? 'تفاصيل الفاتورة' : 'فاتورة $number',
                actions: [
                  BrandTile(
                    onTap: _callPhone,
                    child: const Icon(Icons.call_outlined, color: Color(0xFF2F7D52), size: 22),
                  ),
                  if (_invoiceDetails != null)
                    BrandTile(
                      onTap: _confirmDownload,
                      child: const Icon(Icons.download_rounded, color: BrandColors.crimson, size: 22),
                    ),
                ],
              ),
              Expanded(child: _buildBody()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: BrandColors.crimson));
    }
    if (_errorMessage != null) {
      return BrandEmpty(
        icon: Icons.error_outline_rounded,
        title: 'تعذّر تحميل الفاتورة',
        subtitle: _errorMessage,
        actionText: 'إعادة المحاولة',
        onAction: _loadInvoiceDetails,
      );
    }
    if (_invoiceDetails == null) return const SizedBox.shrink();

    final String invoiceDate = (_invoiceDetails!['invoiceDate'] ?? '---').toString();
    final deliveryDate = _invoiceDetails!['deliveryDate'];
    final bool noDelivery = deliveryDate == null || deliveryDate.toString().isEmpty;
    final num total = num.tryParse('${_invoiceDetails!['invoiceTotal'] ?? 0}') ?? 0;
    final List allItems = _invoiceDetails!['items'] as List<dynamic>? ?? [];
    final List items = _filteredItems;
    final int? orderId = widget.orderId ?? _invoiceDetails?['orderId'];
    final String invoiceNum = (_invoiceDetails?['invoiceNumber'] ?? '').toString();

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        BrandHero(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (UserSession.instance.canViewPrices) ...[
                Text('الإجمالي', style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.72))),
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: brandMoney(total), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
                    TextSpan(text: '  ج.م', style: TextStyle(fontSize: 13, color: Colors.white.withOpacity(0.75))),
                  ]),
                  style: const TextStyle(color: Colors.white),
                ),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  Expanded(child: BrandHeroStat('تاريخ الفاتورة', invoiceDate)),
                  const SizedBox(width: 8),
                  Expanded(child: BrandHeroStat('تاريخ التسليم', noDelivery ? 'لم يتم تأكيده' : deliveryDate.toString())),
                ],
              ),
            ],
          ),
        ).animate().fadeIn(duration: 300.ms),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: BrandButton('عرض الفاتورة', icon: Icons.picture_as_pdf_outlined, secondary: true, small: true, onTap: _openPdf)),
            if (orderId != null) ...[
              const SizedBox(width: 8),
              Expanded(
                child: BrandButton(
                  'تتبع الطلب',
                  icon: Icons.local_shipping_outlined,
                  small: true,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (c) => OrderTrackingScreen(orderId: orderId, invoiceNumber: invoiceNum)),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 20),
        BrandSection(
          'الأصناف',
          trailing: BrandChip(
            _searchQuery.isEmpty ? '${allItems.length}' : 'نتائج: ${items.length}',
            tone: _searchQuery.isEmpty ? BrandTone.grey : BrandTone.crimson,
          ),
        ),
        const SizedBox(height: 12),
        if (allItems.isNotEmpty) ...[
          BrandSearchField(
            controller: _searchController,
            hint: 'ابحث عن صنف بالاسم أو الكود',
            onChanged: (val) => setState(() => _searchQuery = val),
          ),
          const SizedBox(height: 12),
        ],
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              _searchQuery.isNotEmpty ? 'لا توجد نتائج لـ "$_searchQuery"' : 'لا توجد أصناف',
              textAlign: TextAlign.center,
              style: TextStyle(color: BrandColors.ink60),
            ),
          )
        else
          BrandCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(
              children: List.generate(items.length, (i) => _buildItemRow(items[i], i, i == items.length - 1)),
            ),
          ),
      ],
    );
  }

  Widget _buildItemRow(Map<String, dynamic> item, int index, bool isLast) {
    final String itemName = (item['itemName'] ?? '---').toString();
    final String code = (item['itemCode'] ?? '').toString();
    final String qty = (item['qty'] ?? '0').toString();
    final num finalValue = num.tryParse('${item['finalValue'] ?? 0}') ?? 0;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(border: isLast ? null : Border(bottom: BorderSide(color: BrandColors.line))),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(itemName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: BrandColors.ink, height: 1.45)),
                Text(
                  code.isEmpty ? 'الكمية: $qty' : '#$code · الكمية: $qty',
                  style: TextStyle(fontSize: 11.5, color: BrandColors.ink60),
                ),
              ],
            ),
          ),
          if (UserSession.instance.canViewPrices)
            Text('${brandMoney(finalValue)} ج.م', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: BrandColors.ink)),
        ],
      ),
    ).animate().fadeIn(delay: (index * 25).ms, duration: 200.ms);
  }
}