import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../utils/auth_theme.dart';
import '../utils/cart_provider.dart';
import '../utils/user_session.dart';
import '../widgets/brand_widgets.dart';
import '../widgets/net_logo.dart';
import 'cart_screen.dart';
import 'report_details_screen.dart';

/// All the items of a group (brand) in every active price list of the customer,
/// one section per price list. Tapping an item opens its price list on the item's quantity sheet.
class GroupItemsScreen extends StatefulWidget {
  final int groupId;
  final String groupName;
  final String? imageUrl;

  const GroupItemsScreen({super.key, required this.groupId, this.groupName = '', this.imageUrl});

  @override
  State<GroupItemsScreen> createState() => _GroupItemsScreenState();
}

class _GroupSection {
  final int priceListId;
  final String priceListName;
  final String priceListImage;
  final List<Map<String, dynamic>> items = [];

  _GroupSection(this.priceListId, this.priceListName, this.priceListImage);
}

class _GroupItemsScreenState extends State<GroupItemsScreen> {
  final ApiService _api = ApiService();
  final TextEditingController _search = TextEditingController();

  bool _loading = true;
  String? _error;
  String _groupName = '';
  String? _groupImage;
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _groupName = widget.groupName;
    _groupImage = widget.imageUrl;
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await _api.getItemsByGroup(widget.groupId);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res['success'] == true) {
        final data = res['data'] as Map;
        _items = List<Map<String, dynamic>>.from(
            (data['items'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)));
        final String name = (data['groupName'] ?? '').toString();
        if (name.isNotEmpty) _groupName = name;
        final String img = (data['groupImageUrl'] ?? '').toString();
        if (img.isNotEmpty) _groupImage = img;
      } else {
        _error = res['authError'] == true ? 'جلسة غير صالحة' : (res['message'] ?? 'تعذر تحميل الأصناف').toString();
      }
    });
  }

  int _int(dynamic v) => v is int ? v : int.tryParse('${v ?? ''}') ?? 0;

  List<_GroupSection> get _sections {
    final q = _search.text.trim().toLowerCase();
    final Map<int, _GroupSection> map = {};
    for (final it in _items) {
      if (q.isNotEmpty) {
        final name = (it['nameAr'] ?? '').toString().toLowerCase();
        final code = (it['itemCode'] ?? '').toString().toLowerCase();
        if (!name.contains(q) && !code.contains(q)) continue;
      }
      final int listId = _int(it['priceListId']);
      map.putIfAbsent(
        listId,
        () => _GroupSection(listId, (it['priceListName'] ?? '').toString(), (it['priceListImageUrl'] ?? '').toString()),
      );
      map[listId]!.items.add(it);
    }
    return map.values.toList();
  }

  Future<void> _openItem(_GroupSection s, Map<String, dynamic> item) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReportDetailsScreen(
          priceListId: s.priceListId,
          priceListName: s.priceListName,
          preselectedGroupId: widget.groupId,
          initialItemId: _int(item['itemId']),
        ),
      ),
    );
    if (mounted) setState(() {}); // quantities may have changed
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: CartProvider.instance,
      builder: (context, _) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: BrandColors.background,
          body: SafeArea(
            child: Column(
              children: [
                BrandHeader(
                  title: _groupName.isEmpty ? 'المجموعة' : _groupName,
                  subtitle: 'كل الأصناف المتاحة لك من جميع الكشوفات',
                  actions: [
                    if ((_groupImage ?? '').startsWith('http'))
                      NetLogo(
                        url: _groupImage,
                        size: 44,
                        radius: 14,
                        fallback: const Icon(Icons.category_outlined, color: BrandColors.crimson, size: 20),
                      ),
                    BrandTile(
                      badge: CartProvider.instance.totalItemCount,
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CartScreen()))
                          .then((_) => mounted ? setState(() {}) : null),
                      child: const Icon(Icons.shopping_cart_outlined, color: BrandColors.crimson, size: 22),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: BrandSearchField(
                    controller: _search,
                    hint: 'ابحث باسم الصنف أو الكود',
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                Expanded(child: _buildBody()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const BrandLoadingList(count: 6, height: 76);
    if (_error != null) {
      return BrandEmpty(
        icon: Icons.error_outline_rounded,
        title: _error!,
        actionText: 'إعادة المحاولة',
        onAction: _load,
      );
    }
    final sections = _sections;
    if (sections.isEmpty) {
      return RefreshIndicator(
        color: BrandColors.crimson,
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 60),
            BrandEmpty(
              icon: Icons.inventory_2_outlined,
              title: _items.isEmpty ? 'لا توجد أصناف لهذه المجموعة في كشوفاتك' : 'لا توجد نتائج للبحث',
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: BrandColors.crimson,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          for (final s in sections) ...[
            _sectionHeader(s),
            const SizedBox(height: 10),
            for (final it in s.items) ...[
              _itemCard(s, it),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }

  Widget _sectionHeader(_GroupSection s) {
    return Row(
      children: [
        NetLogo(
          url: s.priceListImage,
          size: 36,
          radius: 12,
          fallback: const Icon(Icons.description_outlined, color: BrandColors.crimson, size: 18),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            s.priceListName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: BrandColors.ink),
          ),
        ),
        BrandChip('${s.items.length} صنف'),
      ],
    );
  }

  Widget _itemCard(_GroupSection s, Map<String, dynamic> it) {
    final int itemId = _int(it['itemId']);
    final int inCart = CartProvider.instance.getQuantitiesForList(s.priceListId)[itemId] ?? 0;
    final bool showPrices = UserSession.instance.canViewPrices;
    final num price = (it['price'] as num?) ?? 0;
    final String side = (it['itemSide'] ?? '').toString().trim();

    return BrandCard(
      onTap: () => _openItem(s, it),
      highlight: inCart > 0,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (it['nameAr'] ?? '').toString(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: BrandColors.ink, height: 1.4),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    BrandChip((it['itemCode'] ?? '').toString(), tone: BrandTone.grey),
                    if (side.isNotEmpty) BrandChip(side, tone: BrandTone.grey),
                    if (showPrices) BrandChip('${brandMoney(price)} ج.م', tone: BrandTone.gold),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          inCart > 0
              ? Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: BrandColors.crimson, borderRadius: BorderRadius.circular(12)),
                  child: Text('$inCart',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
                )
              : const BrandIconBox(Icons.add_shopping_cart_rounded, size: 40),
        ],
      ),
    );
  }
}
