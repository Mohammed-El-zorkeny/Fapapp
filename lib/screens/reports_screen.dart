import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../models/price_list_model.dart';
import '../services/api_service.dart';
import '../utils/auth_theme.dart';
import '../utils/cart_provider.dart';
import '../utils/screenshot_protection_mixin.dart';
import 'cart_screen.dart';
import 'report_details_screen.dart';
import 'secure_pdf_viewer.dart';
import '../widgets/net_logo.dart';

class ReportsScreen extends StatefulWidget {
  final int? preselectedGroupId;
  final String? preselectedGroupName;

  const ReportsScreen({super.key, this.preselectedGroupId, this.preselectedGroupName});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen>
    with ScreenshotProtectionMixin {
  final ApiService _apiService = ApiService();
  List<PriceListModel> _priceLists = [];
  List<PriceListModel> _filteredPriceLists = [];
  bool _isLoading = true;
  String? _errorMessage;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    initScreenshotProtection();
    _fetchPriceLists();
    _searchController.addListener(_onSearchChanged);
    // Auto-open first price list if brand was pre-selected
    if (widget.preselectedGroupId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _tryAutoOpenFirstList());
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    disposeScreenshotProtection();
    super.dispose();
  }

  void _onSearchChanged() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredPriceLists = _priceLists.where((list) {
        return list.nameAr.toLowerCase().contains(query) ||
            list.autoNumber.toLowerCase().contains(query);
      }).toList();
    });
  }

  Future<void> _fetchPriceLists() async {
    setState(() => _isLoading = true);
    final result = await _apiService.getPriceLists();

    if (!mounted) return;

    if (result['success']) {
      final List data = result['data'];
      final lists = data.map((json) => PriceListModel.fromJson(json)).toList();
      setState(() {
        _priceLists = lists;
        _filteredPriceLists = lists;
        _isLoading = false;
      });
    } else {
      if (result['authError'] == true) {
        setState(() {
          _errorMessage = 'جلسة غير صالحة، يرجى تسجيل الدخول مرة أخرى';
          _isLoading = false;
        });
      } else {
        setState(() {
          _errorMessage = result['message'];
          _isLoading = false;
        });
      }
    }
  }

  void _tryAutoOpenFirstList() async {
    // Wait until lists are loaded, then open first list with group filter
    int attempts = 0;
    while (_isLoading && attempts < 20) {
      await Future.delayed(const Duration(milliseconds: 300));
      attempts++;
    }
    if (!mounted) return;
    if (_filteredPriceLists.isNotEmpty) {
      final first = _filteredPriceLists.first;
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ReportDetailsScreen(
              priceListId: first.id,
              priceListName: first.nameAr,
              preselectedGroupId: widget.preselectedGroupId,
            ),
          ),
        );
      }
    }
  }

  void _openSecurePdf(BuildContext context, PriceListModel list) {
    if (list.priceListUrlPdf.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لا يوجد ملف PDF متاح لهذا الكشف')),
      );
      return;
    }

    Navigator.push(context, MaterialPageRoute(
      builder: (context) => SecurePdfViewer(title: list.nameAr, filePath: list.priceListUrlPdf),
    ));
  }

  void _navigateToDetails(BuildContext context, PriceListModel list) {
    Navigator.push(context, MaterialPageRoute(
      builder: (c) => ReportDetailsScreen(priceListId: list.id, priceListName: list.nameAr),
    ));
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
              _buildAppBar(),
              _buildSearchBar(),
              _buildStatsBar(),
              Expanded(child: _buildReportsList()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _whiteTile({required Widget child, VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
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

  Widget _buildAppBar() {
    return AnimatedBuilder(
      animation: CartProvider.instance,
      builder: (context, _) {
        final cartCount = CartProvider.instance.totalItemCount;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              _whiteTile(
                onTap: () => Navigator.pop(context),
                child: const Icon(Icons.arrow_forward_ios_rounded, color: BrandColors.ink, size: 18),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text('الكشوفات', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: BrandColors.ink)),
              ),
              _whiteTile(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CartScreen())),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Icon(Icons.shopping_cart_outlined, color: BrandColors.crimson, size: 23),
                    if (cartCount > 0)
                      Positioned(
                        top: -12,
                        left: -12,
                        child: Container(
                          constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: BrandColors.crimson,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: BrandColors.background, width: 2),
                          ),
                          child: Text('$cartCount',
                              style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ).animate().fadeIn(duration: 300.ms),
        );
      },
    );
  }

  // Always visible search
  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: BrandColors.crimsonDeep.withOpacity(0.06), blurRadius: 8, offset: const Offset(0, 2))],
        ),
        child: Row(
          children: [
            Icon(Icons.search_rounded, color: BrandColors.ink40, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _searchController,
                style: const TextStyle(fontSize: 14, color: BrandColors.ink),
                decoration: InputDecoration(
                  hintText: 'ابحث باسم الكشف أو رقمه',
                  hintStyle: TextStyle(fontSize: 13, color: BrandColors.ink40),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            if (_searchController.text.isNotEmpty)
              GestureDetector(
                onTap: () => _searchController.clear(),
                child: Icon(Icons.close_rounded, size: 18, color: BrandColors.ink40),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsBar() {
    final int n = _filteredPriceLists.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          _isLoading ? 'جاري تحميل الكشوفات...' : (n == 1 ? 'كشف واحد متاح' : '$n كشوفات متاحة'),
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: BrandColors.ink60),
        ),
      ),
    );
  }

  Widget _buildReportsList() {
    if (_isLoading) {
      return ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: 3,
        itemBuilder: (c, i) => _buildShimmerCard(),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline_rounded, size: 56, color: BrandColors.ink40),
              const SizedBox(height: 16),
              Text(_errorMessage!, textAlign: TextAlign.center, style: TextStyle(color: BrandColors.ink60, fontSize: 14)),
              const SizedBox(height: 20),
              SizedBox(width: 200, child: AuthPrimaryButton(text: 'إعادة المحاولة', onPressed: _fetchPriceLists)),
            ],
          ),
        ),
      );
    }

    if (_filteredPriceLists.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), boxShadow: BrandColors.softShadow),
              child: const Icon(Icons.description_outlined, color: BrandColors.crimson, size: 32),
            ),
            const SizedBox(height: 16),
            const Text('لا توجد كشوفات', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: BrandColors.ink)),
            const SizedBox(height: 4),
            Text(
              _searchController.text.isEmpty ? 'لا توجد كشوفات متاحة حاليًا' : 'لا توجد نتائج مطابقة للبحث',
              style: TextStyle(fontSize: 13, color: BrandColors.ink60),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _fetchPriceLists,
      color: BrandColors.crimson,
      child: AnimatedBuilder(
        animation: CartProvider.instance,
        builder: (context, _) => ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          itemCount: _filteredPriceLists.length,
          separatorBuilder: (_, __) => const SizedBox(height: 16),
          itemBuilder: (context, index) => _buildReportCard(context, _filteredPriceLists[index], index),
        ),
      ),
    );
  }

  Widget _buildShimmerCard() {
    return Container(
      height: 170,
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
    ).animate(onPlay: (c) => c.repeat()).shimmer(duration: 1200.ms, color: BrandColors.crimson.withOpacity(0.06));
  }

  /// "31/12/2026" style end date, or null when the list has none.
  String? _validUntil(PriceListModel list) {
    final raw = list.endDate.trim();
    if (raw.isEmpty) return null;
    final dt = DateTime.tryParse(raw);
    if (dt == null) return raw;
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  Widget _tag(IconData icon, String text, {Color? bg, Color? fg}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg ?? const Color(0xFFF3EEED), borderRadius: BorderRadius.circular(99)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg ?? BrandColors.ink60),
          const SizedBox(width: 4),
          Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg ?? BrandColors.ink60)),
        ],
      ),
    );
  }

  Widget _buildReportCard(BuildContext context, PriceListModel list, int index) {
    final int inCart = CartProvider.instance.getQuantitiesForList(list.id).length;
    final String? until = _validUntil(list);
    final String subtitle = list.messageAr.isNotEmpty ? list.messageAr : list.autoNumber;

    return GestureDetector(
      onTap: () => _navigateToDetails(context, list),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: BrandColors.crimsonDeep.withOpacity(0.06), blurRadius: 8, offset: const Offset(0, 2))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                NetLogo(
                  url: list.imageUrl,
                  size: 48,
                  fallback: const Icon(Icons.description_outlined, color: BrandColors.crimson, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(list.nameAr,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: BrandColors.ink, height: 1.35)),
                      if (subtitle.isNotEmpty)
                        Text(subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: BrandColors.ink60)),
                    ],
                  ),
                ),
              ],
            ),
            if (until != null || inCart > 0) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (until != null) _tag(Icons.event_outlined, 'ساري حتى $until'),
                  if (inCart > 0)
                    _tag(Icons.shopping_cart_outlined, 'في السلة: $inCart ${inCart == 1 ? 'صنف' : 'أصناف'}',
                        bg: BrandColors.crimson08, fg: BrandColors.crimson),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 10,
                  child: _cardButton(
                    icon: Icons.picture_as_pdf_outlined,
                    label: 'عرض PDF',
                    primary: false,
                    onTap: () => _openSecurePdf(context, list),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 14,
                  child: _cardButton(
                    icon: Icons.add_shopping_cart_rounded,
                    label: inCart > 0 ? 'أكمل الطلب' : 'إنشاء طلب',
                    primary: true,
                    onTap: () => _navigateToDetails(context, list),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ).animate().fadeIn(delay: (index * 50).ms, duration: 300.ms).slideY(begin: 0.04, end: 0);
  }

  Widget _cardButton({required IconData icon, required String label, required bool primary, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: primary ? BrandColors.crimson : BrandColors.crimson.withOpacity(0.05),
          borderRadius: BorderRadius.circular(14),
          boxShadow: primary
              ? [BoxShadow(color: BrandColors.crimson.withOpacity(0.25), blurRadius: 14, offset: const Offset(0, 6))]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: primary ? Colors.white : BrandColors.crimson),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: primary ? Colors.white : BrandColors.crimson)),
          ],
        ),
      ),
    );
  }
}