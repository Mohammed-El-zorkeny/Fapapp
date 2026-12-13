import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../utils/auth_theme.dart';
import '../widgets/brand_widgets.dart';
import '../services/api_service.dart';
import '../utils/user_session.dart';
import 'order_edit_screen.dart';
import 'order_view_screen.dart';

class OrdersScreen extends StatefulWidget {
  final int initialIndex;
  const OrdersScreen({super.key, this.initialIndex = 0});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen>
    with SingleTickerProviderStateMixin {
  final ApiService _apiService = ApiService();

  List<dynamic> _orders = [];
  bool _isLoading = true;
  String? _errorMessage;
  int _selectedTab = 0;

  final List<_TabItem> _tabs = const [
    _TabItem(label: 'جديد', statusFilter: 'NEW', icon: Icons.fiber_new_rounded),
    _TabItem(label: 'تم إرساله', statusFilter: 'SEND', icon: Icons.send_rounded),
    _TabItem(label: 'قيد العمل', statusFilter: 'WORK', icon: Icons.build_circle_outlined),
    _TabItem(label: 'انتظار الرد', statusFilter: 'WAIT', icon: Icons.pending_actions),
  ];

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialIndex > 3 ? 0 : widget.initialIndex;
    _loadOrders();
  }

  Future<void> _loadOrders() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final result = await _apiService.getMyOrders();
      if (mounted) {
        setState(() {
          _isLoading = false;
          if (result['success']) {
            _orders = result['data'] ?? [];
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

  List<dynamic> _getFiltered(String statusFilter) {
    return _orders.where((order) {
      final statusCode = (order['statusCode'] ?? '').toString().toUpperCase();
      if (statusFilter == 'NEW') return statusCode == 'NEW';
      if (statusFilter == 'SEND') return statusCode == 'SEND';
      if (statusFilter == 'WORK') {
        return statusCode == 'WORK' ||
            statusCode == 'RECEIVED' ||
            statusCode == 'IN_PROGRESS' ||
            statusCode == 'PROCESSING';
      }
      if (statusFilter == 'WAIT') {
        return statusCode == 'WAIT' ||
            statusCode == 'PENDING' ||
            statusCode == 'SEND_TO_CLIENT';
      }
      return false;
    }).toList();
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
                title: 'طلباتي',
                subtitle: _isLoading ? null : '${_orders.length} طلب',
                actions: [
                  BrandTile(
                    onTap: _isLoading ? null : _loadOrders,
                    child: _isLoading
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: BrandColors.crimson))
                        : const Icon(Icons.refresh_rounded, color: BrandColors.crimson, size: 22),
                  ),
                ],
              ),
              BrandTabs(
                labels: _tabs.map((t) => t.label).toList(),
                counts: _tabs.map((t) {
                  final n = _getFiltered(t.statusFilter).length;
                  return n > 0 ? n : null;
                }).toList(),
                index: _selectedTab,
                onTap: (i) => setState(() => _selectedTab = i),
              ),
              const SizedBox(height: 12),
              Expanded(child: _buildContent()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    if (_isLoading) return const BrandLoadingList(count: 3, height: 170);

    if (_errorMessage != null) {
      return BrandEmpty(
        icon: Icons.wifi_off_rounded,
        title: 'تعذّر تحميل الطلبات',
        subtitle: _errorMessage,
        actionText: 'إعادة المحاولة',
        onAction: _loadOrders,
      );
    }

    final tab = _tabs[_selectedTab];
    final filtered = _getFiltered(tab.statusFilter);

    if (filtered.isEmpty) {
      return BrandEmpty(
        icon: tab.icon,
        title: 'لا توجد طلبات',
        subtitle: 'لا توجد طلبات في قسم "${tab.label}" حاليًا',
      );
    }

    return RefreshIndicator(
      onRefresh: _loadOrders,
      color: BrandColors.crimson,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        itemCount: filtered.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) => _buildOrderCard(filtered[index], index, tab.statusFilter)
            .animate()
            .fadeIn(delay: (index * 50).ms, duration: 300.ms)
            .slideY(begin: 0.05, end: 0),
      ),
    );
  }

  Widget _buildOrderCard(Map<String, dynamic> order, int index, String statusFilter) {
    final String statusAr = (order['statusAr'] ?? '---').toString();
    final String statusCode = (order['statusCode'] ?? statusFilter).toString().toUpperCase();
    final String date = (order['invDate'] ?? '---').toString();
    final String autoNumber = (order['autoNumber'] ?? '---').toString();

    String total;
    if (statusCode == 'NEW' || statusCode == 'SEND' || statusCode == 'RECEIVED') {
      total = (order['totalBefore'] ?? order['finalValue'] ?? '0').toString();
    } else {
      total = (order['finalValue'] ?? '0').toString();
    }

    final rawId = order['orderId'] ?? order['id'];
    final int? orderId = rawId is int ? rawId : int.tryParse('${rawId ?? ''}');
    final bool waiting = statusFilter == 'WAIT' || statusCode == 'SEND_TO_CLIENT';

    return BrandCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BrandIconBox(Icons.receipt_long_outlined, tone: _statusTone(statusCode)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(autoNumber, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: BrandColors.ink)),
                    Text(date, style: TextStyle(fontSize: 12, color: BrandColors.ink60)),
                  ],
                ),
              ),
              BrandChip(statusFilter == 'NEW' ? 'جديد' : statusAr, tone: _statusTone(statusCode)),
            ],
          ),

          if (statusFilter == 'WORK' || statusCode == 'RECEIVED') ...[
            const SizedBox(height: 12),
            const BrandNote(
              'تم استلام طلبكم بنجاح، ويجري حاليًا العمل على مراجعته. سيتم الرد خلال يومين.',
              tone: BrandTone.blue,
            ),
          ],

          if (waiting) ...[
            const SizedBox(height: 12),
            _buildWaitTotalUI(order),
          ] else if (UserSession.instance.canViewPrices) ...[
            Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Divider(height: 1, color: BrandColors.line)),
            Row(
              children: [
                Expanded(child: Text('إجمالي الطلب', style: TextStyle(fontSize: 12.5, color: BrandColors.ink60))),
                Text('${brandMoney(num.tryParse(total) ?? 0)} ج.م',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: BrandColors.ink)),
              ],
            ),
          ],

          const SizedBox(height: 12),
          _buildActionRow(statusFilter, statusCode, orderId, totalAfter: double.tryParse(order['totalAfter']?.toString() ?? '')),
        ],
      ),
    );
  }

  Widget _buildActionRow(String statusFilter, String statusCode, int? orderId, {double? totalAfter}) {
    void openView({double? approved}) {
      if (orderId == null) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      Navigator.push(context, MaterialPageRoute(builder: (_) => OrderViewScreen(orderId: orderId, approvedTotal: approved)));
    }

    if (statusFilter == 'NEW') {
      return BrandButton(
        'تعديل الطلب',
        icon: Icons.edit_outlined,
        secondary: true,
        small: true,
        onTap: () {
          if (orderId == null) return;
          Navigator.push(context, MaterialPageRoute(builder: (_) => OrderEditScreen(orderId: orderId))).then((v) {
            if (v == true) _loadOrders();
          });
        },
      );
    }
    if (statusFilter == 'WAIT' || statusCode == 'SEND_TO_CLIENT') {
      return Row(
        children: [
          Expanded(child: BrandButton('مشاهدة', icon: Icons.visibility_outlined, secondary: true, small: true, onTap: () => openView(approved: totalAfter))),
          const SizedBox(width: 8),
          Expanded(
            child: BrandButton('تأكيد الطلب', icon: Icons.check_rounded, small: true, onTap: () {
              if (orderId != null) _showConfirmOrderDialog(orderId);
            }),
          ),
        ],
      );
    }
    return BrandButton('مشاهدة الطلب', icon: Icons.visibility_outlined, secondary: true, small: true, onTap: () => openView());
  }

  void _showSendToPlanningDialog(int? orderId) {
    if (orderId == null) return;
    showDialog(
      context: context,
      builder: (context) => _buildDialog(
        icon: Icons.send_rounded,
        tone: BrandTone.crimson,
        title: 'إرسال للتخطيط',
        content: 'هل أنت متأكد من رغبتك في إرسال هذا الطلب إلى التخطيط؟\nلا يمكن التراجع عن هذه الخطوة.',
        confirmLabel: 'إرسال',
        onConfirm: () {
          Navigator.pop(context);
          _updateOrderStatus(orderId, 'SEND', 'تم إرسال الطلب');
        },
      ),
    );
  }

  void _showConfirmOrderDialog(int orderId) {
    showDialog(
      context: context,
      builder: (context) => _buildDialog(
        icon: Icons.check_rounded,
        tone: BrandTone.ok,
        title: 'تأكيد الطلب',
        content: 'هل أنت متأكد من رغبتك في تأكيد هذا الطلب؟',
        confirmLabel: 'تأكيد',
        onConfirm: () {
          Navigator.pop(context);
          _updateOrderStatus(orderId, 'ANSWERED_BY_CLIENT', 'تم تأكيد الطلب');
        },
      ),
    );
  }

  Widget _buildDialog({
    required IconData icon,
    required BrandTone tone,
    required String title,
    required String content,
    required String confirmLabel,
    required VoidCallback onConfirm,
  }) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Column(
          children: [
            BrandIconBox(icon, tone: tone, size: 56),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          ],
        ),
        content: Text(content, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: BrandColors.ink60, height: 1.7)),
        actions: [
          Row(
            children: [
              Expanded(child: BrandButton('إلغاء', secondary: true, small: true, onTap: () => Navigator.pop(context))),
              const SizedBox(width: 8),
              Expanded(child: BrandButton(confirmLabel, small: true, onTap: onConfirm)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWaitTotalUI(Map<String, dynamic> order) {
    final tBeforeStr = order['totalBefore']?.toString() ?? '-';
    final tAfterStr = order['totalAfter']?.toString() ?? '-';
    final tBefore = double.tryParse(tBeforeStr) ?? 0;
    final tAfter = double.tryParse(tAfterStr) ?? 0;
    final bool isMatch = tBefore > 0 && tBefore == tAfter;
    final bool isChanged = tBefore > 0 && tAfter < tBefore;
    final double shown = tAfter > 0 ? tAfter : tBefore;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isMatch)
          const BrandNote('تم عمل طلبك بالكامل وجميع الكميات المطلوبة', tone: BrandTone.ok, icon: Icons.check_circle_outline_rounded)
        else if (isChanged)
          const BrandNote('تم تعديل بعض كميات أو أصناف هذا الطلب من قبل التخطيط', tone: BrandTone.warn, icon: Icons.schedule_rounded),
        if (UserSession.instance.canViewPrices) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(isChanged ? 'الإجمالي المعتمد' : 'إجمالي الطلب', style: TextStyle(fontSize: 12.5, color: BrandColors.ink60)),
              ),
              if (isChanged) ...[
                Text(brandMoney(tBefore),
                    style: TextStyle(fontSize: 12, color: BrandColors.ink40, decoration: TextDecoration.lineThrough)),
                const SizedBox(width: 8),
              ],
              Text('${brandMoney(shown)} ج.م',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: isChanged ? BrandColors.crimson : BrandColors.ink)),
            ],
          ),
        ],
      ],
    );
  }
  Future<void> _updateOrderStatus(
    int orderId,
    String status,
    String notes,
  ) async {
    setState(() => _isLoading = true);
    final result = await _apiService.updateOrderStatus(
      orderId: orderId,
      status: status,
      notes: notes,
    );
    if (mounted) {
      if (result['success']) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result['message'] ?? 'تم التحديث بنجاح',
            ),
            backgroundColor: const Color(0xFF2F7D52),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
        _loadOrders();
      } else {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result['message'] ?? 'فشل التحديث',
            ),
            backgroundColor: BrandColors.crimson,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    }
  }

  BrandTone _statusTone(String code) {
    switch (code.toUpperCase()) {
      case 'NEW':
      case 'SEND':
        return BrandTone.blue;
      case 'RECEIVED':
      case 'WORK':
      case 'IN_PROGRESS':
      case 'PROCESSING':
        return BrandTone.crimson;
      case 'WAIT':
      case 'PENDING':
      case 'SEND_TO_CLIENT':
        return BrandTone.warn;
      case 'INVOICE':
      case 'DELIVERED':
        return BrandTone.ok;
      default:
        return BrandTone.grey;
    }
  }
}
class _TabItem {
  final String label;
  final String statusFilter;
  final IconData icon;
  const _TabItem({
    required this.label,
    required this.statusFilter,
    required this.icon,
  });
}
