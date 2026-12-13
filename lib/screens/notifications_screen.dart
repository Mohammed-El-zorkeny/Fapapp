import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../services/api_service.dart';
import '../utils/auth_theme.dart';
import '../widgets/brand_widgets.dart';
import 'package:intl/intl.dart' as intl;
import 'order_view_screen.dart';
import 'report_details_screen.dart';
import 'reports_screen.dart';
import 'orders_screen.dart';
import '../services/invoice_notification_router.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> with SingleTickerProviderStateMixin {
  final ApiService _apiService = ApiService();
  List<dynamic> _notifications = [];
  bool _isLoading = true;
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadNotifications();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  List<dynamic> get _unreadNotifications => _notifications.where((n) => (n['isRead'] ?? n['IS_READ'] ?? 0) == 0).toList();
  List<dynamic> get _readNotifications => _notifications.where((n) => (n['isRead'] ?? n['IS_READ'] ?? 0) == 1).toList();

  Future<void> _loadNotifications() async {
    setState(() => _isLoading = true);
    final response = await _apiService.getMyNotifications();
    if (response['success']) {
      setState(() {
        _notifications = response['data'];
        _isLoading = false;
      });
    } else {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(response['message'] ?? 'فشل تحميل الإشعارات')),
        );
      }
    }
  }

  Future<void> _markAsRead(int? id) async {
    final response = await _apiService.markNotificationAsRead(id);
    if (response['success']) {
      _loadNotifications();
    }
  }

  void _handleNotificationClick(Map<String, dynamic> notification) {
    if (notification['isRead'] == 0 || notification['IS_READ'] == 0) {
      _markAsRead(notification['id'] ?? notification['ID']);
    }

    String? screen = notification['screenName'] ?? notification['SCREEN_NAME'];
    var refId = notification['referenceId'] ?? notification['REFERENCE_ID'];

    if (InvoiceNotificationRouter.handles(screen) && refId != null) {
      InvoiceNotificationRouter.open(Navigator.of(context), screen!, refId);
    } else if (screen == 'ORDER_VIEW' && refId != null) {
      Navigator.push(context, MaterialPageRoute(builder: (context) => OrderViewScreen(orderId: int.parse(refId.toString()))));
    } else if (screen == 'REPORT_DETAILS' && refId != null) {
      String listName = notification['refName'] ?? notification['REF_NAME'] ?? 'تفاصيل الكشف';
      Navigator.push(context, MaterialPageRoute(builder: (context) => ReportDetailsScreen(priceListId: int.parse(refId.toString()), priceListName: listName)));
    } else if (screen == 'REPORTS') {
      Navigator.push(context, MaterialPageRoute(builder: (context) => const ReportsScreen()));
    } else if (screen == 'ORDERS_WORK') {
      Navigator.push(context, MaterialPageRoute(builder: (context) => const OrdersScreen(initialIndex: 2)));
    } else if (screen == 'ORDERS_WAIT') {
      Navigator.push(context, MaterialPageRoute(builder: (context) => const OrdersScreen(initialIndex: 3)));
    }
  }

  String _formatTimeAgo(String dateStr) {
    try {
      DateTime dt = DateTime.parse(dateStr);
      final now = DateTime.now();
      final diff = now.difference(dt);
      if (diff.inMinutes < 1) return 'الآن';
      if (diff.inMinutes < 60) return 'منذ ${diff.inMinutes} دقيقة';
      if (diff.inHours < 24) return 'منذ ${diff.inHours} ساعة';
      if (diff.inDays < 7) return 'منذ ${diff.inDays} يوم';
      return intl.DateFormat('yyyy/MM/dd', 'en_US').format(dt);
    } catch (e) {
      return dateStr;
    }
  }

  IconData _getNotifIcon(String? screen) {
    if (screen == 'ORDER_VIEW' || screen == 'ORDERS_WORK' || screen == 'ORDERS_WAIT') return Icons.shopping_bag_outlined;
    if (screen == 'REPORT_DETAILS' || screen == 'REPORTS') return Icons.description_outlined;
    return Icons.notifications_outlined;
  }

  bool _isToday(Map<String, dynamic> item) {
    final dt = DateTime.tryParse((item['createdAt'] ?? item['CREATED_AT'] ?? '').toString());
    if (dt == null) return false;
    final now = DateTime.now();
    return dt.year == now.year && dt.month == now.month && dt.day == now.day;
  }

  @override
  Widget build(BuildContext context) {
    final int unread = _unreadNotifications.length;
    return Scaffold(
      backgroundColor: BrandColors.background,
      body: SafeArea(
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            children: [
              BrandHeader(
                title: 'الإشعارات',
                subtitle: unread > 0 ? '$unread غير مقروءة' : null,
                actions: [
                  if (unread > 0)
                    GestureDetector(
                      onTap: () => _markAsRead(null),
                      child: const BrandChip('قراءة الكل', icon: Icons.done_all_rounded),
                    ),
                ],
              ),
              AnimatedBuilder(
                animation: _tabController,
                builder: (context, _) => BrandTabs(
                  labels: const ['الكل', 'غير مقروء', 'مقروء'],
                  counts: [_notifications.length, unread, null],
                  index: _tabController.index,
                  onTap: (i) => _tabController.animateTo(i),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: _isLoading
                    ? const BrandLoadingList(count: 5, height: 80)
                    : TabBarView(
                        controller: _tabController,
                        children: [
                          _buildNotificationList(_notifications),
                          _buildNotificationList(_unreadNotifications),
                          _buildNotificationList(_readNotifications),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationList(List<dynamic> notifications) {
    if (notifications.isEmpty) {
      return const BrandEmpty(
        icon: Icons.notifications_none_rounded,
        title: 'لا توجد إشعارات',
        subtitle: 'ستظهر الإشعارات الجديدة هنا',
      );
    }

    // "Today" then "Earlier"
    final items = notifications.cast<Map<String, dynamic>>();
    final today = items.where(_isToday).toList();
    final earlier = items.where((n) => !_isToday(n)).toList();
    final rows = <Widget>[];
    void addGroup(String label, List<Map<String, dynamic>> group) {
      if (group.isEmpty) return;
      rows.add(Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: BrandColors.ink60)),
      ));
      for (final n in group) {
        rows.add(Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _buildNotificationCard(n, rows.length).animate().fadeIn(duration: 250.ms),
        ));
      }
    }

    addGroup('اليوم', today);
    addGroup('سابقًا', earlier);

    return RefreshIndicator(
      onRefresh: _loadNotifications,
      color: BrandColors.crimson,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: rows),
    );
  }

  Widget _buildNotificationCard(Map<String, dynamic> item, int index) {
    final bool isRead = (item['isRead'] ?? item['IS_READ'] ?? 0) == 1;
    final String dateStr = (item['createdAt'] ?? item['CREATED_AT'] ?? '').toString();
    final String? screen = item['screenName'] ?? item['SCREEN_NAME'];

    return Dismissible(
      key: Key('notif_${item['id'] ?? item['ID'] ?? index}'),
      direction: isRead ? DismissDirection.none : DismissDirection.startToEnd,
      background: Container(
        alignment: AlignmentDirectional.centerStart,
        padding: const EdgeInsetsDirectional.only(start: 24),
        decoration: BoxDecoration(color: const Color(0xFF2F7D52), borderRadius: BorderRadius.circular(20)),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.done_all_rounded, color: Colors.white, size: 20),
            SizedBox(width: 6),
            Text('تم القراءة', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
          ],
        ),
      ),
      onDismissed: (direction) => _markAsRead(item['id'] ?? item['ID']),
      child: Opacity(
        opacity: isRead ? 0.75 : 1,
        child: BrandCard(
          onTap: () => _handleNotificationClick(item),
          padding: const EdgeInsets.all(14),
          accent: isRead ? null : BrandColors.crimson,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BrandIconBox(_getNotifIcon(screen), tone: isRead ? BrandTone.grey : BrandTone.crimson),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (item['title'] ?? item['TITLE'] ?? 'إشعار جديد').toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: BrandColors.ink),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      (item['body'] ?? item['BODY'] ?? '').toString(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: BrandColors.ink60, fontSize: 12, height: 1.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(_formatTimeAgo(dateStr), style: TextStyle(fontSize: 11, color: BrandColors.ink40)),
                  if (!isRead) ...[
                    const SizedBox(height: 8),
                    Container(width: 8, height: 8, decoration: const BoxDecoration(color: BrandColors.crimson, shape: BoxShape.circle)),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}