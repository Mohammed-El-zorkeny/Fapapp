import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../services/api_service.dart';
import '../utils/auth_theme.dart';
import '../widgets/brand_widgets.dart';
import '../models/order_details_model.dart';
import '../utils/user_session.dart';
import '../utils/font_size_provider.dart';
import 'secure_pdf_viewer.dart';

class DottedLinePainterLocal extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    var paint = Paint()
      ..color = Colors.grey.shade300
      ..strokeWidth = 1.0;

    var max = size.height;
    var dashWidth = 4.0;
    var dashSpace = 4.0;
    double startY = 0;

    while (startY < max) {
      canvas.drawLine(
        Offset(size.width / 2, startY),
        Offset(size.width / 2, startY + dashWidth),
        paint,
      );
      startY += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}

class OrderViewScreen extends StatefulWidget {
  final int orderId;
  final double? approvedTotal;

  const OrderViewScreen({super.key, required this.orderId, this.approvedTotal});

  @override
  State<OrderViewScreen> createState() => _OrderViewScreenState();
}

class _OrderViewScreenState extends State<OrderViewScreen> {
  bool _isLoading = true;
  OrderDetailsModel? _orderDetails;

  @override
  void initState() {
    super.initState();
    _loadOrderDetails();
  }

  Future<void> _loadOrderDetails() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final response = await ApiService().getOrderDetails(widget.orderId);
      if (mounted) {
        if (response['success'] == true && response['data'] != null) {
          setState(() {
            _orderDetails = OrderDetailsModel.fromJson(response['data']);
            _isLoading = false;
          });
        } else {
          setState(() => _isLoading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(response['message'] ?? 'فشل تحميل بيانات الطلب'),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('حدث خطأ أثناء تحميل البيانات')),
        );
      }
    }
  }

  BrandTone _statusTone(String code) {
    switch (code.toUpperCase()) {
      case 'NEW':
        return BrandTone.blue;
      case 'WAIT':
      case 'SEND_TO_CLIENT':
        return BrandTone.warn;
      case 'ANSWERED_BY_CLIENT':
      case 'DONE':
      case 'INVOICED':
        return BrandTone.ok;
      default:
        return BrandTone.crimson;
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = _orderDetails?.orderInfo;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: BrandColors.background,
        body: SafeArea(
          child: Column(
            children: [
              BrandHeader(
                title: info == null ? 'تفاصيل الطلب' : 'طلب ${info.autoNumberBra}',
                subtitle: info?.invDate,
                actions: [
                  if (info != null && info.statusAr.isNotEmpty) BrandChip(info.statusAr, tone: _statusTone(info.statusCode)),
                ],
              ),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator(color: BrandColors.crimson))
                    : _orderDetails == null
                        ? BrandEmpty(
                            icon: Icons.receipt_long_outlined,
                            title: 'لم يتم العثور على بيانات',
                            actionText: 'إعادة المحاولة',
                            onAction: _loadOrderDetails,
                          )
                        : RefreshIndicator(
                            onRefresh: _loadOrderDetails,
                            color: BrandColors.crimson,
                            child: ListView(
                              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                              children: [
                                _buildOrderSummaryCard(),
                                if (_hasPdf) ...[const SizedBox(height: 12), _buildPdfRow()],
                                const SizedBox(height: 20),
                                BrandSection(
                                  'الأصناف المطلوبة',
                                  trailing: BrandChip('${_orderDetails!.selectedItems.length}', tone: BrandTone.grey),
                                ),
                                const SizedBox(height: 12),
                                ..._buildItemsList(),
                              ],
                            ),
                          ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: _buildBottomBar(),
      ),
    );
  }

  bool get _hasPdf {
    if (_orderDetails == null) return false;
    final code = _orderDetails!.orderInfo.statusCode.toUpperCase();
    final pdfUrl = _orderDetails!.orderInfo.urlpdf;
    return pdfUrl != null && pdfUrl.isNotEmpty && (code == 'WAIT' || code == 'SEND_TO_CLIENT');
  }

  Widget _buildPdfRow() {
    final info = _orderDetails!.orderInfo;
    return BrandCard(
      padding: const EdgeInsets.all(12),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => SecurePdfViewer(title: 'فاتورة رقم ${info.autoNumberBra}', filePath: info.urlpdf!),
        ),
      ),
      child: Row(
        children: [
          const BrandIconBox(Icons.picture_as_pdf_outlined, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('فاتورة رقم ${info.autoNumberBra}',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: BrandColors.ink)),
                Text('معاينة / تحميل الفاتورة', style: TextStyle(fontSize: 11.5, color: BrandColors.ink60)),
              ],
            ),
          ),
          Icon(Icons.arrow_back_ios_new_rounded, size: 14, color: BrandColors.ink40),
        ],
      ),
    );
  }

  Widget? _buildBottomBar() {
    if (_orderDetails == null) return null;
    final statusCode = _orderDetails!.orderInfo.statusCode.toUpperCase();
    if (statusCode != 'WAIT' && statusCode != 'SEND_TO_CLIENT') return null;
    return BrandBottomPanel(
      child: BrandButton(
        'تأكيد الطلب',
        icon: Icons.check_rounded,
        onTap: () => _showConfirmOrderDialog(_orderDetails!.orderInfo.orderId),
      ),
    );
  }
  void _showConfirmOrderDialog(int orderId) {
    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Column(
            children: const [
              BrandIconBox(Icons.check_rounded, tone: BrandTone.ok, size: 56),
              SizedBox(height: 12),
              Text('تأكيد الطلب', style: TextStyle(fontWeight: FontWeight.w800)),
            ],
          ),
          content: const Text('هل أنت متأكد من رغبتك في تأكيد هذا الطلب؟', textAlign: TextAlign.center),
          actions: [
            Row(
              children: [
                Expanded(child: BrandButton('إلغاء', secondary: true, small: true, onTap: () => Navigator.pop(context))),
                const SizedBox(width: 8),
                Expanded(
                  child: BrandButton(
                    'تأكيد',
                    small: true,
                    onTap: () {
                      Navigator.pop(context);
                      _updateOrderStatus(orderId, 'ANSWERED_BY_CLIENT', 'تم تأكيد الطلب');
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
  Future<void> _updateOrderStatus(
    int orderId,
    String status,
    String notes,
  ) async {
    setState(() => _isLoading = true);
    final result = await ApiService().updateOrderStatus(
      orderId: orderId,
      status: status,
      notes: notes,
    );
    if (mounted) {
      if (result['success']) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message'] ?? 'تم التحديث بنجاح'),
            backgroundColor: const Color(0xFF2F7D52),
          ),
        );
        _loadOrderDetails();
      } else {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message'] ?? 'فشل التحديث'),
            backgroundColor: BrandColors.crimson,
          ),
        );
      }
    }
  }

  Widget _buildOrderSummaryCard() {
    final info = _orderDetails!.orderInfo;
    final bool approved = widget.approvedTotal != null && widget.approvedTotal! > 0;
    final double total = approved ? widget.approvedTotal! : info.orderTotal.toDouble();
    final int count = _orderDetails!.selectedItems.length;

    return BrandHero(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (UserSession.instance.canViewPrices) ...[
            Text(approved ? 'الإجمالي المعتمد' : 'إجمالي الطلب',
                style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.72))),
            Text.rich(
              TextSpan(children: [
                TextSpan(text: brandMoney(total), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
                TextSpan(text: '  ج.م', style: TextStyle(fontSize: 13, color: Colors.white.withOpacity(0.75))),
              ]),
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 8),
          ] else
            Text('طلب ${info.autoNumberBra}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
          Text('$count ${count == 1 ? 'صنف' : 'أصناف'} · ${info.invDate}',
              style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.8))),
        ],
      ),
    ).animate().fadeIn(duration: 300.ms);
  }

  List<Widget> _buildItemsList() {
    final items = _orderDetails!.selectedItems;
    if (items.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Text('لا توجد أصناف', textAlign: TextAlign.center, style: TextStyle(color: BrandColors.ink60)),
        ),
      ];
    }

    return List.generate(items.length, (index) {
      final item = items[index];
      final num shownQty = item.qtyPlan ?? item.qty;
      final bool changed = item.qtyPlan != null && item.qtyPlan != item.qty;
      final String side = (item.itemSide ?? '').trim().toUpperCase();

      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: BrandCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.nameAr,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: BrandColors.ink,
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5 * FontSizeProvider.instance.scale,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            BrandChip('#${item.itemCode}', tone: BrandTone.grey),
                            if (side.isNotEmpty) BrandChip(side, tone: BrandTone.blue),
                            if (changed) const BrandChip('تم التعديل', tone: BrandTone.warn),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        changed ? '$shownQty من ${item.qty}' : '× $shownQty',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: changed ? const Color(0xFF9A6408) : BrandColors.ink,
                        ),
                      ),
                      if (UserSession.instance.canViewPrices)
                        Text('${brandMoney(item.price)} ج.م', style: TextStyle(fontSize: 11.5, color: BrandColors.ink60)),
                    ],
                  ),
                ],
              ),
              if (item.notes != null && item.notes!.isNotEmpty) ...[
                const SizedBox(height: 10),
                BrandNote(item.notes!, tone: BrandTone.warn, icon: Icons.sticky_note_2_outlined),
              ],
              if (item.dtlId != null)
                GestureDetector(
                  onTap: () => _showEditNotesDialog(item.dtlId!, item.notes ?? ''),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Row(
                      children: [
                        const Icon(Icons.edit_note_rounded, size: 18, color: BrandColors.crimson),
                        const SizedBox(width: 4),
                        Text(
                          (item.notes ?? '').isEmpty ? 'إضافة ملاحظة' : 'تعديل الملاحظة',
                          style: const TextStyle(fontSize: 12, color: BrandColors.crimson, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ).animate().fadeIn(delay: (40 * index).ms, duration: 250.ms);
    });
  }

  void _showEditNotesDialog(int dtlId, String currentNotes) {
    final controller = TextEditingController(text: currentNotes);
    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text('ملاحظات الصنف', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          content: TextField(
            controller: controller,
            maxLines: 3,
            decoration: authInputDecoration(hint: 'اكتب ملاحظاتك هنا...', fillColor: BrandColors.background),
          ),
          actions: [
            Row(
              children: [
                Expanded(child: BrandButton('إلغاء', secondary: true, small: true, onTap: () => Navigator.pop(context))),
                const SizedBox(width: 8),
                Expanded(
                  child: BrandButton(
                    'حفظ',
                    small: true,
                    onTap: () async {
                      Navigator.pop(context);
                      final result = await ApiService().updateItemNotes(dtlId: dtlId, notes: controller.text);
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(result['message'] ?? (result['success'] == true ? 'تم الحفظ' : 'فشل الحفظ')),
                          backgroundColor: result['success'] == true ? const Color(0xFF2F7D52) : BrandColors.crimson,
                        ),
                      );
                      if (result['success'] == true) _loadOrderDetails();
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}