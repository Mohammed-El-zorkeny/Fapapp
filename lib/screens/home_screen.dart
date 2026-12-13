import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../utils/auth_theme.dart';
import 'reports_screen.dart';
import '../services/storage_service.dart';
import '../services/api_service.dart';
import '../services/cart_sync_service.dart';
import 'user_profile_screen.dart';
import 'notifications_screen.dart';
import 'orders_screen.dart';
import 'statement_screen.dart';
import 'invoices_screen.dart';
import 'group_items_screen.dart';
import '../services/ad_router.dart';
import '../widgets/net_logo.dart';
import 'loyalty_points_screen.dart';
import '../utils/user_session.dart';

class _QuickAction {
  final String title;
  final IconData icon;
  _QuickAction(this.title, this.icon);
}

/// Customer home: header, ads banner, location hint, services, "what's new", floating nav.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _userName = 'زائر';
  String? _locationLink;
  int _selectedNavIndex = 0;
  final ApiService _apiService = ApiService();
  bool _hasUnreadNotifications = false;

  // Advertisements
  List<Map<String, dynamic>> _ads = [];
  bool _adsLoading = true;
  List<Map<String, dynamic>> _cardAds = [];
  bool _cardAdsLoading = true;

  // Groups (brands) that have items in the customer's price lists
  List<Map<String, dynamic>> _groups = [];
  bool _groupsLoading = true;

  // Banner carousel
  final PageController _bannerController = PageController();
  int _bannerIndex = 0;
  Timer? _bannerTimer;

  late List<_QuickAction> _quickActions;

  @override
  void initState() {
    super.initState();
    // Restore the customer's saved cart and keep it saved on the server
    CartSyncService.instance.start();
    _initQuickActions();
    _loadUserData();
    _loadNotificationsState();
    _loadAds();
    _loadCardAds();
    _loadGroups();
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _bannerController.dispose();
    super.dispose();
  }

  void _initQuickActions() {
    _quickActions = [
      _QuickAction('الكشوفات', Icons.description_outlined),
      _QuickAction('الطلبات', Icons.shopping_bag_outlined),
    ];
    if (UserSession.instance.canViewPrices) {
      _quickActions.addAll([
        _QuickAction('كشف الحساب', Icons.account_balance_outlined),
        _QuickAction('الفواتير', Icons.receipt_long_outlined),
      ]);
    }
    _quickActions.add(_QuickAction('نقاطي', Icons.stars_rounded));
  }

  Future<void> _loadUserData() async {
    final storage = StorageService();
    final name = await storage.getUserNameAr();
    final userData = await storage.getUserData();
    if (mounted) {
      setState(() {
        if (name != null) _userName = name;
        if (userData != null) {
          _locationLink = userData['locationLink'];
        }
      });
    }
  }

  /// Only used to show the red dot on the bell.
  Future<void> _loadNotificationsState() async {
    final response = await _apiService.getMyNotifications();
    if (mounted && response['success'] == true) {
      final all = response['data'] as List<dynamic>? ?? [];
      setState(() {
        _hasUnreadNotifications = all.any((n) => ((n as Map)['isRead'] ?? n['IS_READ'] ?? 0) != 1);
      });
    }
  }

  /// Pull-to-refresh: reloads everything on the home screen and drops cached ad images
  /// so a replaced image (same ad, new picture) shows up immediately.
  Future<void> _refreshAll() async {
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    setState(() {
      _adsLoading = true;
      _cardAdsLoading = true;
      _groupsLoading = true;
    });
    await Future.wait([
      _loadUserData(),
      _loadAds(),
      _loadCardAds(),
      _loadGroups(),
      _loadNotificationsState(),
    ]);
  }

  Future<void> _loadAds() async {
    final result = await _apiService.getAds(adType: 'FULL');
    if (mounted) {
      setState(() {
        _adsLoading = false;
        if (result['success']) {
          final all = List<Map<String, dynamic>>.from(result['data']);
          // last 3 ads only
          _ads = all.length > 3 ? all.sublist(all.length - 3) : all;
        }
      });
      _startBannerAutoPlay();
    }
  }

  Future<void> _loadCardAds() async {
    final result = await _apiService.getAds(adType: 'CARD');
    if (mounted) {
      setState(() {
        _cardAdsLoading = false;
        if (result['success']) {
          _cardAds = List<Map<String, dynamic>>.from(result['data']);
        }
      });
    }
  }

  Future<void> _loadGroups() async {
    final result = await _apiService.getStockGroups();
    if (!mounted) return;
    setState(() {
      _groupsLoading = false;
      if (result['success'] == true) {
        _groups = List<Map<String, dynamic>>.from(
                (result['data'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)))
            // only groups with items in the customer's lists (older servers send no count: keep them)
            .where((g) => g['itemsCount'] == null || (int.tryParse('${g['itemsCount']}') ?? 0) > 0)
            .toList();
      }
    });
  }

  void _startBannerAutoPlay() {
    _bannerTimer?.cancel();
    if (_ads.length < 2) return;
    _bannerTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !_bannerController.hasClients) return;
      final next = (_bannerIndex + 1) % _ads.length;
      _bannerController.animateToPage(next, duration: 500.ms, curve: Curves.easeOutCubic);
    });
  }

  void _navigateToAction(int index) {
    if (index >= _quickActions.length) return;
    final String title = _quickActions[index].title;
    Widget screen;
    if (title == 'الكشوفات') {
      screen = const ReportsScreen();
    } else if (title == 'الطلبات') {
      screen = const OrdersScreen();
    } else if (title == 'كشف الحساب') {
      screen = const StatementScreen();
    } else if (title == 'الفواتير') {
      screen = const InvoicesScreen();
    } else if (title == 'نقاطي') {
      screen = const LoyaltyPointsScreen();
    } else {
      return;
    }
    Navigator.push(context, MaterialPageRoute(builder: (c) => screen));
  }

  String get _greeting => DateTime.now().hour < 12 ? 'صباح الخير' : 'مساء الخير';

  @override
  Widget build(BuildContext context) {
    final bool missingLocation = _locationLink == null || _locationLink!.isEmpty;

    return Scaffold(
      backgroundColor: BrandColors.background,
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: RefreshIndicator(
            color: BrandColors.crimson,
            onRefresh: _refreshAll,
            child: ListView(
              // Clamping (Android-style) so the pull-down always reaches the refresh indicator.
              physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
              children: [
                _buildHeader(),
                const SizedBox(height: 20),
                _buildBanner(),
                if (missingLocation) ...[
                  const SizedBox(height: 20),
                  _buildLocationHint(),
                ],
                const SizedBox(height: 24),
                _sectionTitle('الخدمات'),
                const SizedBox(height: 12),
                _buildServices(),
                if (_groupsLoading || _groups.isNotEmpty) ...[
                  const SizedBox(height: 28),
                  _sectionTitle('المجموعات'),
                  const SizedBox(height: 12),
                  _buildGroups(),
                ],
                if (_cardAdsLoading || _cardAds.isNotEmpty) ...[
                  const SizedBox(height: 28),
                  _sectionTitle('كل ما هو جديد'),
                  const SizedBox(height: 12),
                  _buildWhatsNew(),
                ],
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  // ─────────────── Header ───────────────
  Widget _buildHeader() {
    return Row(
      children: [
        const AuthLogoTile(size: 52),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_greeting, style: TextStyle(fontSize: 12, color: BrandColors.ink60)),
              Text(
                _userName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: BrandColors.ink, height: 1.3),
              ),
            ],
          ),
        ),
        _whiteTile(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (c) => const NotificationsScreen()))
              .then((_) => _loadNotificationsState()),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              const Icon(Icons.notifications_none_rounded, color: BrandColors.ink, size: 24),
              if (_hasUnreadNotifications)
                Positioned(
                  top: 0,
                  right: 1,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: BrandColors.crimson,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    ).animate().fadeIn(duration: 350.ms);
  }

  Widget _whiteTile({required Widget child, VoidCallback? onTap, double size = 44}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: BrandColors.softShadow,
        ),
        child: child,
      ),
    );
  }

  Widget _sectionTitle(String title, {VoidCallback? onMore}) {
    return Row(
      children: [
        Text(title, style: GoogleFonts.cairo(fontSize: 18, fontWeight: FontWeight.w800, color: BrandColors.ink)),
        const Spacer(),
        if (onMore != null)
          GestureDetector(
            onTap: onMore,
            child: const Text('عرض الكل', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: BrandColors.crimson)),
          ),
      ],
    );
  }

  // ─────────────── Ads banner (2:1, designed images) ───────────────
  Widget _buildBanner() {
    if (_adsLoading) {
      return AspectRatio(
        aspectRatio: 2,
        child: Container(
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
        ).animate(onPlay: (c) => c.repeat()).shimmer(duration: 1200.ms, color: BrandColors.crimson.withOpacity(0.06)),
      );
    }
    if (_ads.isEmpty) return const SizedBox.shrink();

    return Column(
      children: [
        AspectRatio(
          aspectRatio: 2,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(color: BrandColors.crimsonDeep.withOpacity(0.12), blurRadius: 24, offset: const Offset(0, 8)),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: PageView.builder(
                controller: _bannerController,
                itemCount: _ads.length,
                onPageChanged: (i) => setState(() => _bannerIndex = i),
                itemBuilder: (context, i) => _buildBannerSlide(_ads[i]),
              ),
            ),
          ),
        ),
        if (_ads.length > 1) ...[
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_ads.length, (i) {
              final bool on = i == _bannerIndex;
              return AnimatedContainer(
                duration: 250.ms,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: on ? 20 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: on ? BrandColors.crimson : BrandColors.ink40.withOpacity(0.25),
                  borderRadius: BorderRadius.circular(6),
                ),
              );
            }),
          ),
        ],
      ],
    ).animate().fadeIn(delay: 100.ms, duration: 400.ms);
  }

  Widget _buildBannerSlide(Map<String, dynamic> ad) {
    final String imageUrl = (ad['imageUrl'] ?? '').toString().split(',').first.trim();
    final String title = (ad['titleAr'] ?? ad['title'] ?? '').toString();
    final String body = (ad['descriptionAr'] ?? ad['body'] ?? ad['description'] ?? '')
        .toString()
        .replaceAll(RegExp(r'[#*\[\]\(\)\r\n]'), ' ');

    // Fallback when the ad has no designed image: crimson card with the text
    final Widget textCard = Container(
      decoration: const BoxDecoration(gradient: BrandColors.header),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(title, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white, height: 1.35)),
          const SizedBox(height: 6),
          Text(body, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.8))),
        ],
      ),
    );

    return GestureDetector(
      onTap: () => AdRouter.open(context, ad),
      child: imageUrl.startsWith('http')
          ? Image.network(webHtmlElementStrategy: WebHtmlElementStrategy.prefer, 
              imageUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => textCard,
              loadingBuilder: (context, child, progress) =>
                  progress == null ? child : Container(color: BrandColors.crimsonDeep),
            )
          : textCard,
    );
  }

  // ─────────────── Location hint ───────────────
  Widget _buildLocationHint() {
    const Color warn = Color(0xFF9A6408);
    return GestureDetector(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (c) => const UserProfileScreen()))
          .then((_) => _loadUserData()),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(color: const Color(0xFFFBF1DE), borderRadius: BorderRadius.circular(16)),
        child: Row(
          children: [
            const Icon(Icons.location_on_outlined, color: warn, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(text: 'أكمل عنوانك', style: TextStyle(fontWeight: FontWeight.w800, color: warn)),
                    TextSpan(text: ' لنوصل طلباتك بدقة', style: TextStyle(color: BrandColors.ink80)),
                  ],
                ),
                style: const TextStyle(fontSize: 12.5),
              ),
            ),
            const Text('إكمال', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: warn)),
          ],
        ),
      ),
    ).animate().fadeIn(delay: 150.ms, duration: 400.ms);
  }

  // ─────────────── Services: small, all in one row ───────────────
  Widget _buildServices() {
    return Row(
      children: List.generate(_quickActions.length, (i) {
        final action = _quickActions[i];
        return Expanded(
          child: GestureDetector(
            onTap: () => _navigateToAction(i),
            behavior: HitTestBehavior.opaque,
            child: Column(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: BrandColors.softShadow,
                  ),
                  child: Icon(action.icon, color: BrandColors.crimson, size: 26),
                ),
                const SizedBox(height: 8),
                Text(
                  action.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.cairo(fontSize: 12.5, fontWeight: FontWeight.w800, color: BrandColors.ink),
                ),
              ],
            ),
          ).animate().fadeIn(delay: (200 + i * 60).ms).scale(begin: const Offset(0.9, 0.9)),
        );
      }),
    );
  }

  // ─────────────── What's new (CARD ads) ───────────────
  // ─────────────── Groups (brands): all their items in the customer's lists ───────────────
  Widget _buildGroups() {
    if (_groupsLoading) {
      return SizedBox(
        height: 96,
        child: Row(
          children: List.generate(4, (i) => Container(
                width: 72,
                margin: const EdgeInsetsDirectional.only(end: 12),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
              ).animate(onPlay: (c) => c.repeat()).shimmer(duration: 1200.ms, color: BrandColors.crimson.withOpacity(0.06))),
        ),
      );
    }
    return SizedBox(
      height: 96,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: _groups.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, i) => _buildGroupTile(_groups[i]).animate().fadeIn(delay: (200 + i * 40).ms),
      ),
    );
  }

  Widget _buildGroupTile(Map<String, dynamic> g) {
    final int id = int.tryParse('${g['id']}') ?? 0;
    final String name = (g['nameAr'] ?? '').toString().trim();
    final String imageUrl = (g['imageUrl'] ?? '').toString().trim();
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => GroupItemsScreen(groupId: id, groupName: name, imageUrl: imageUrl)),
      ),
      child: SizedBox(
        width: 72,
        child: Column(
          children: [
            NetLogo(
              url: imageUrl,
              size: 64,
              radius: 20,
              fallback: Text(
                name.length > 3 ? name.substring(0, 3) : name,
                style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.w800, color: BrandColors.crimson),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.w700, color: BrandColors.ink),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWhatsNew() {
    if (_cardAdsLoading) {
      return SizedBox(
        height: 196,
        child: Row(
          children: List.generate(2, (i) => Container(
                width: 150,
                margin: const EdgeInsetsDirectional.only(end: 12),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
              ).animate(onPlay: (c) => c.repeat()).shimmer(duration: 1200.ms, color: BrandColors.crimson.withOpacity(0.06))),
        ),
      );
    }

    return SizedBox(
      height: 196,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: _cardAds.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, i) => _buildProductCard(_cardAds[i]).animate().fadeIn(delay: (300 + i * 60).ms),
      ),
    );
  }

  Widget _buildProductCard(Map<String, dynamic> ad) {
    final String title = (ad['titleAr'] ?? ad['title'] ?? '').toString();
    final String body = (ad['descriptionAr'] ?? '').toString().replaceAll(RegExp(r'[#*\[\]\(\)\r\n]'), ' ');
    final List<String> imageUrls = (ad['imageUrl'] ?? '')
        .toString()
        .split(',')
        .map((u) => u.trim())
        .where((u) => u.startsWith('http'))
        .toList();

    final Widget placeholder = Container(
      color: const Color(0xFFF2E8E9),
      child: const Icon(Icons.inventory_2_outlined, color: BrandColors.crimson, size: 40),
    );

    return GestureDetector(
      onTap: () => AdRouter.open(context, ad),
      child: Container(
        width: 150,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: BrandColors.crimsonDeep.withOpacity(0.06), blurRadius: 8, offset: const Offset(0, 2))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                height: 110,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    imageUrls.isNotEmpty
                        ? Image.network(webHtmlElementStrategy: WebHtmlElementStrategy.prefer, imageUrls.first, fit: BoxFit.cover, errorBuilder: (_, __, ___) => placeholder)
                        : placeholder,
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                        decoration: BoxDecoration(color: const Color(0xFFF5EEDF), borderRadius: BorderRadius.circular(99)),
                        child: const Text('جديد', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFFB08A4A))),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
              child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: BrandColors.ink)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(body, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: BrandColors.ink60)),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────── Floating bottom nav ───────────────
  Widget _buildBottomNav() {
    final bool prices = UserSession.instance.canViewPrices;
    final items = <({IconData icon, String label, Widget? screen})>[
      (icon: Icons.home_outlined, label: 'الرئيسية', screen: null),
      (icon: Icons.shopping_bag_outlined, label: 'طلباتي', screen: const OrdersScreen()),
      (icon: Icons.description_outlined, label: 'الكشوفات', screen: const ReportsScreen()),
      if (prices) (icon: Icons.receipt_long_outlined, label: 'فواتيري', screen: const InvoicesScreen()),
      (icon: Icons.person_outline, label: 'حسابي', screen: const UserProfileScreen()),
    ];

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(color: BrandColors.crimsonDeep.withOpacity(0.14), blurRadius: 30, offset: const Offset(0, 10)),
              ],
            ),
            child: Row(
              children: List.generate(items.length, (i) {
                final item = items[i];
                final bool on = i == _selectedNavIndex;
                return Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () async {
                      if (item.screen == null) return;
                      setState(() => _selectedNavIndex = i);
                      await Navigator.push(context, MaterialPageRoute(builder: (c) => item.screen!));
                      // back on the home page
                      if (mounted) setState(() => _selectedNavIndex = 0);
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedContainer(
                          duration: 200.ms,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          decoration: BoxDecoration(
                            color: on ? BrandColors.crimson08 : Colors.transparent,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Icon(item.icon, size: 22, color: on ? BrandColors.crimson : BrandColors.ink40),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.label,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                            color: on ? BrandColors.crimson : BrandColors.ink40,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}
