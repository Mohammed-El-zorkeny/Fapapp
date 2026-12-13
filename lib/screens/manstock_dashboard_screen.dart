import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import '../utils/app_colors.dart';
import '../services/storage_service.dart';
import '../utils/user_session.dart';
import '../services/bot_chat_service.dart';
import 'bot_chat_screen.dart';

import 'login_screen.dart';
import 'item_card_screen.dart';
import 'location_edit_screen.dart';
import 'purchase_deliveries_screen.dart';
import 'stock_count_screen.dart';
import 'user_profile_screen.dart';
import 'notifications_screen.dart';
import 'delivery_invoices_list_screen.dart';
import 'store_return_deliveries_screen.dart';
import 'order_preparation_screen.dart';

class ManstockDashboardScreen extends StatefulWidget {
  const ManstockDashboardScreen({super.key});

  @override
  State<ManstockDashboardScreen> createState() =>
      _ManstockDashboardScreenState();
}

class _ManstockDashboardScreenState extends State<ManstockDashboardScreen> with WidgetsBindingObserver {
  String _userName = 'مسؤول المخزن';
  final int _notificationCount = 0;
  bool _assistantAllowed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadUserData();
    _refreshPermissions();
    _checkAssistant();
  }

  Future<void> _checkAssistant() async {
    final reply = await BotChatService().access();
    if (mounted && reply.ok && reply.data['allowed'] == true) {
      setState(() => _assistantAllowed = true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Coming back to the app re-reads the permissions (no logout needed)
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshPermissions();
  }

  Future<void> _refreshPermissions() async {
    final changed = await UserSession.instance.refreshStaffPermissions();
    if (changed && mounted) setState(() {});
  }

  Future<void> _loadUserData() async {
    final storage = StorageService();
    final userData = await storage.getUserData();
    if (userData != null && mounted) {
      setState(() {
        _userName = userData['nameArabic'] ?? 'مسؤول المخزن';
      });
    }
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          backgroundColor: Colors.white,
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.logout_rounded,
                  color: Colors.red.shade700,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'تسجيل الخروج',
                style: GoogleFonts.cairo(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  color: AppColors.textDark,
                ),
              ),
            ],
          ),
          content: Text(
            'هل أنت متأكد من رغبتك في تسجيل الخروج من منظومة المخازن؟',
            style: GoogleFonts.cairo(
              fontSize: 14,
              color: AppColors.textMedium,
            ),
          ),
          actionsPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(
                'إلغاء',
                style: GoogleFonts.cairo(
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              ),
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                'تسجيل الخروج',
                style: GoogleFonts.cairo(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (confirm == true) {
      final storage = StorageService();
      await storage.clearAll();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Collect action items based on permissions
    final allCards = <_DashboardCardData>[];

    // 1. Stock Count (الجرد)
    if (UserSession.instance.canStockCount) {
      allCards.add(
        _DashboardCardData(
          title: 'جرد الأصناف',
          icon: Icons.inventory_2_rounded,
          gradient: const [Color(0xFFFF9F43), Color(0xFFFF5252)],
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const StockCountScreen(),
              ),
            );
          },
        ),
      );
    }

    // 2. Item Card (كارت صنف)
    if (UserSession.instance.canViewItemCard) {
      allCards.add(
        _DashboardCardData(
          title: 'كارت صنف',
          icon: Icons.qr_code_scanner_rounded,
          gradient: const [Color(0xFF00ECE6), Color(0xFF0083B0)],
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const ItemCardScreen(),
              ),
            );
          },
        ),
      );
    }

    // 3. Location Edit (تعديل موقع)
    if (UserSession.instance.canChangeLocation) {
      allCards.add(
        _DashboardCardData(
          title: 'تعديل موقع',
          icon: Icons.edit_location_alt_rounded,
          gradient: const [Color(0xFF7F00FF), Color(0xFFE100FF)],
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const LocationEditScreen(),
              ),
            );
          },
        ),
      );
    }

    // 4. Purchase Deliveries (استلام المشتريات)
    if (UserSession.instance.canPurchaseDelivery) {
      allCards.add(
        _DashboardCardData(
          title: 'استلام المشتريات',
          icon: Icons.local_shipping_rounded,
          gradient: const [Color(0xFF11998E), Color(0xFF38EF7D)],
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const PurchaseDeliveriesScreen(),
              ),
            );
          },
        ),
      );
    }

    // 5. Review Invoices (مراجعة الفواتير)
    if (UserSession.instance.canReviewDeliveryInvoices) {
      allCards.add(
        _DashboardCardData(
          title: 'مراجعة الفواتير',
          icon: Icons.rate_review_rounded,
          gradient: const [Color(0xFF2193B0), Color(0xFF6DD5ED)],
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const DeliveryInvoicesListScreen(),
              ),
            );
          },
        ),
      );
    }

    // 6. Return Deliveries (استلام المرتجعات)
    if (UserSession.instance.canReturnDelivery) {
      allCards.add(
        _DashboardCardData(
          title: 'استلام المرتجعات',
          icon: Icons.assignment_return_rounded,
          gradient: const [Color(0xFFFF416C), Color(0xFFFF4B2B)],
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const StoreReturnDeliveriesScreen(),
              ),
            );
          },
        ),
      );
    }

    // 7. Order Preparation (التجهيز)
    if (UserSession.instance.canPrepareOrders) {
      allCards.add(
        _DashboardCardData(
          title: 'التجهيز',
          icon: Icons.inventory_rounded,
          gradient: const [Color(0xFF56CCF2), Color(0xFF2F80ED)],
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const OrderPreparationScreen(),
              ),
            );
          },
        ),
      );
    }

    // Management assistant: only for a user the server has on the assistant's list
    if (_assistantAllowed) {
      allCards.add(
        _DashboardCardData(
          title: 'المساعد',
          icon: Icons.auto_awesome_rounded,
          gradient: const [Color(0xFFE21C34), Color(0xFF500B28)],
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const BotChatScreen()),
            );
          },
        ),
      );
    }

    // 7. Account (حسابي)
    allCards.add(
      _DashboardCardData(
        title: 'حسابي',
        icon: Icons.person_rounded,
        gradient: const [Color(0xFF3A6073), Color(0xFF162839)],
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const UserProfileScreen(),
            ),
          );
        },
      ),
    );

    // 8. Logout (تسجيل الخروج)
    allCards.add(
      _DashboardCardData(
        title: 'تسجيل الخروج',
        icon: Icons.logout_rounded,
        gradient: const [Color(0xFFCB2D3E), Color(0xFFEF473A)],
        onTap: _logout,
      ),
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
      body: SafeArea(
        top: false,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            children: [
              // Sleek Compact Header
              _buildHeroHeader(),

              // Body Grid with 3 Items Per Row (Fits without scrolling)
              Expanded(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  child: allCards.isEmpty
                      ? _buildNoPermissionsBanner()
                      : GridView.builder(
                          physics: const BouncingScrollPhysics(),
                          itemCount: allCards.length,
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                            childAspectRatio: 0.95,
                          ),
                          itemBuilder: (context, index) {
                            return _buildModernCard(allCards[index], index);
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

  Widget _buildHeroHeader() {
    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(24),
          bottomRight: Radius.circular(24),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.25),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Action Bar
              Row(
                children: [
                  // User Avatar & Info
                  GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const UserProfileScreen(),
                        ),
                      );
                    },
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.2),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.4),
                          width: 1.5,
                        ),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.warehouse_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _userName,
                          style: GoogleFonts.cairo(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(
                                color: Color(0xFF00FF87),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'مسؤول إدارة المخازن',
                              style: GoogleFonts.cairo(
                                fontSize: 11,
                                color: Colors.white.withValues(alpha: 0.85),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Notifications Icon
                  Stack(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          icon: const Icon(
                            Icons.notifications_none_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    const NotificationsScreen(),
                              ),
                            );
                          },
                        ),
                      ),
                      if (_notificationCount > 0)
                        Positioned(
                          right: 2,
                          top: 2,
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: const BoxDecoration(
                              color: Color(0xFFFF3E3E),
                              shape: BoxShape.circle,
                            ),
                            constraints: const BoxConstraints(
                              minWidth: 15,
                              minHeight: 15,
                            ),
                            child: Text(
                              _notificationCount > 9
                                  ? '9+'
                                  : '$_notificationCount',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 8),

                  // Logout Shortcut
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      icon: const Icon(
                        Icons.logout_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                      onPressed: _logout,
                      tooltip: 'تسجيل الخروج',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModernCard(_DashboardCardData card, int index) {
    return InkWell(
      onTap: card.onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: card.gradient.first.withValues(alpha: 0.08),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
          border: Border.all(
            color: card.gradient.first.withValues(alpha: 0.12),
            width: 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Icon Container
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: card.gradient,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(13),
                boxShadow: [
                  BoxShadow(
                    color: card.gradient.first.withValues(alpha: 0.32),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Icon(
                card.icon,
                color: Colors.white,
                size: 22,
              ),
            ),
            const SizedBox(height: 8),
            // Title Text (No Subtitle)
            Text(
              card.title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.cairo(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppColors.textDark,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    )
        .animate()
        .fadeIn(duration: Duration(milliseconds: 150 + (index * 30)))
        .scale(
          begin: const Offset(0.92, 0.92),
          end: const Offset(1, 1),
          curve: Curves.easeOutCubic,
        );
  }

  Widget _buildNoPermissionsBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.amber.shade300,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.warning_amber_rounded,
            size: 56,
            color: Colors.amber.shade800,
          ),
          const SizedBox(height: 14),
          Text(
            'لا توجد صلاحيات نشطة',
            style: GoogleFonts.cairo(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.amber.shade900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'لا تملك صلاحية الوصول لأي من شاشات عمليات المخازن حالياً. يرجى مراجعة مدير النظام لتحديث الصلاحيات.',
            textAlign: TextAlign.center,
            style: GoogleFonts.cairo(
              fontSize: 13,
              color: Colors.amber.shade800,
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardCardData {
  final String title;
  final IconData icon;
  final List<Color> gradient;
  final VoidCallback onTap;

  _DashboardCardData({
    required this.title,
    required this.icon,
    required this.gradient,
    required this.onTap,
  });
}
