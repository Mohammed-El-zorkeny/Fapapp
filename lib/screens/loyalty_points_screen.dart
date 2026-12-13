import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../utils/auth_theme.dart';
import '../widgets/brand_widgets.dart';

/// "نقاطي": the customer's loyalty points, tier, history and redeem requests.
class LoyaltyPointsScreen extends StatefulWidget {
  const LoyaltyPointsScreen({super.key});

  @override
  State<LoyaltyPointsScreen> createState() => _LoyaltyPointsScreenState();
}

class _LoyaltyPointsScreenState extends State<LoyaltyPointsScreen> {
  final ApiService _api = ApiService();

  bool _loading = true;
  String? _error;
  Map<String, dynamic> _data = {};
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final res = await _api.getMyLoyaltyPoints();
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res['success'] == true) {
        _data = Map<String, dynamic>.from(res['data'] ?? {});
        _error = null;
      } else {
        _error = res['message']?.toString() ?? 'تعذر تحميل النقاط';
      }
    });
  }

  // ───────────────────────── data helpers
  num _num(dynamic v) => v is num ? v : num.tryParse('${v ?? ''}') ?? 0;
  num get _balance => _num(_data['balance']);
  num get _step => _num(_data['redeemStep']) == 0 ? 100 : _num(_data['redeemStep']);
  Map<String, dynamic>? get _tier => _data['tier'] is Map ? Map<String, dynamic>.from(_data['tier']) : null;
  Map<String, dynamic>? get _nextTier => _data['nextTier'] is Map ? Map<String, dynamic>.from(_data['nextTier']) : null;
  num get _tierPct => _num(_tier?['discountPct']);
  List<Map<String, dynamic>> _list(String key) =>
      (_data[key] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  Map<String, dynamic>? get _openRequest {
    for (final r in _list('requests')) {
      if (r['status'] == 'PENDING' || r['status'] == 'APPROVED') return r;
    }
    return null;
  }

  /// Most points allowed in one redeem request (null = no limit).
  num? get _maxPerRequest => _data['maxRedeemPoints'] == null ? null : _num(_data['maxRedeemPoints']);

  /// Highest discount % of the customer's tier in one request (null = no limit).
  num? get _tierMaxPct => _tier?['maxDiscountPct'] == null ? null : _num(_tier?['maxDiscountPct']);

  /// Largest number of points that can be redeemed now (a multiple of the step, within the request limit).
  int get _maxRedeemable {
    num top = _balance;
    final num? limit = _maxPerRequest;
    if (limit != null && limit > 0 && limit < top) top = limit;
    return (top ~/ _step * _step).toInt();
  }

  /// Discount % for a number of points: points / step x tier rate, never above the tier maximum.
  num _redeemPct(num points) {
    final num pct = points / _step * _tierPct;
    final num? cap = _tierMaxPct;
    return (cap != null && pct > cap) ? cap : pct;
  }

  String _pct(num v) => '${brandMoney(v)}%';

  String _date(dynamic iso) {
    final d = DateTime.tryParse('${iso ?? ''}');
    if (d == null) return '';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  // ───────────────────────── actions
  Future<void> _openRedeemSheet() async {
    final int max = _maxRedeemable;
    final int step = _step.toInt();
    int points = step;

    final int? chosen = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final num pct = _redeemPct(points);
          final bool capped = _tierMaxPct != null && points / step * _tierPct > _tierMaxPct!;
          return Directionality(
            textDirection: TextDirection.rtl,
            child: Container(
              decoration: const BoxDecoration(
                color: BrandColors.background,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + MediaQuery.of(ctx).padding.bottom),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(color: BrandColors.ink.withOpacity(0.12), borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('استبدال النقاط',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: BrandColors.ink)),
                  const SizedBox(height: 4),
                  Text('كل $step نقطة = خصم ${_pct(_tierPct)} على فاتورة قادمة (${_tier?['nameAr'] ?? ''})',
                      style: TextStyle(fontSize: 13, color: BrandColors.ink60)),
                  const SizedBox(height: 20),
                  BrandCard(
                    child: Column(
                      children: [
                        Text('عدد النقاط', style: TextStyle(fontSize: 12, color: BrandColors.ink60)),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _roundButton(Icons.add_rounded, points + step <= max ? () => setSheet(() => points += step) : null),
                            SizedBox(
                              width: 120,
                              child: Text(brandMoney(points),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: BrandColors.crimson)),
                            ),
                            _roundButton(Icons.remove_rounded, points - step >= step ? () => setSheet(() => points -= step) : null),
                          ],
                        ),
                        const SizedBox(height: 8),
                        GestureDetector(
                          onTap: () => setSheet(() => points = max),
                          child: Text('أقصى استبدال متاح (${brandMoney(max)} نقطة)',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: BrandColors.crimson)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  BrandCard(
                    highlight: true,
                    child: Row(
                      children: [
                        const BrandIconBox(Icons.local_offer_outlined, tone: BrandTone.gold, size: 40),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('الخصم الذي ستحصل عليه', style: TextStyle(fontSize: 12, color: BrandColors.ink60)),
                              Text('${_pct(pct)} على فاتورتك القادمة',
                                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: BrandColors.ink)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (capped) ...[
                    const SizedBox(height: 8),
                    Text('أقصى خصم لمستواك في الطلب الواحد ${_pct(_tierMaxPct!)}',
                        style: TextStyle(fontSize: 12, color: BrandColors.ink60)),
                  ],
                  if (_maxPerRequest != null) ...[
                    const SizedBox(height: 8),
                    Text('أقصى استبدال في الطلب الواحد ${brandMoney(_maxPerRequest!)} نقطة',
                        style: TextStyle(fontSize: 12, color: BrandColors.ink60)),
                  ],
                  if (_data['maxDiscountValue'] != null) ...[
                    const SizedBox(height: 8),
                    Text('الحد الأقصى للخصم ${brandMoney(_num(_data['maxDiscountValue']))} ج.م',
                        style: TextStyle(fontSize: 12, color: BrandColors.ink60)),
                  ],
                  const SizedBox(height: 12),
                  const BrandNote('الخصم يُطبق على فاتورة قادمة فقط ولا يُصرف نقدًا. يُخصم عدد النقاط من رصيدك عند إرسال الطلب، ويُعاد إليه إذا رُفض الطلب أو ألغيته قبل المراجعة.'),
                  const SizedBox(height: 16),
                  BrandButton('إرسال طلب الاستبدال', icon: Icons.send_rounded, onTap: () => Navigator.pop(ctx, points)),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (chosen == null || !mounted) return;
    _showBusy();
    final res = await _api.redeemLoyaltyPoints(chosen);
    if (!mounted) return;
    Navigator.pop(context);
    _toast(res['message']?.toString().isNotEmpty == true
        ? res['message'].toString()
        : (res['success'] == true ? 'تم إرسال الطلب' : 'تعذر إرسال الطلب'));
    if (res['success'] == true) {
      setState(() => _tab = 1);
      _load();
    }
  }

  Future<void> _cancelRequest(Map<String, dynamic> r) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('إلغاء طلب الاستبدال',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: BrandColors.ink)),
          content: Text('ستعود ${brandMoney(_num(r['points']))} نقطة إلى رصيدك.',
              style: TextStyle(fontSize: 14, color: BrandColors.ink80)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('رجوع', style: TextStyle(color: BrandColors.ink60, fontWeight: FontWeight.w700)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('إلغاء الطلب', style: TextStyle(color: BrandColors.crimson, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    _showBusy();
    final res = await _api.cancelLoyaltyRequest(_num(r['id']).toInt());
    if (!mounted) return;
    Navigator.pop(context);
    _toast(res['message']?.toString().isNotEmpty == true ? res['message'].toString() : 'تعذر إلغاء الطلب');
    if (res['success'] == true) _load();
  }

  void _showBusy() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator(color: BrandColors.crimson)),
    );
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg, textAlign: TextAlign.right), behavior: SnackBarBehavior.floating),
    );
  }

  Widget _roundButton(IconData icon, VoidCallback? onTap) {
    final bool on = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: on ? BrandColors.crimson : const Color(0xFFE9E4E3),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(icon, color: on ? Colors.white : BrandColors.ink40),
      ),
    );
  }

  // ───────────────────────── build
  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: BrandColors.background,
        // top only: the bottom panel adds the bottom inset itself
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              BrandHeader(
                title: 'نقاطي',
                subtitle: _tier != null ? 'المستوى ${_tier!['nameAr']}' : 'برنامج نقاط الولاء',
              ),
              Expanded(child: _buildBody()),
              if (!_loading && _error == null) _buildBottomBar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Padding(padding: EdgeInsets.only(top: 16), child: BrandLoadingList(count: 4, height: 110));
    }
    if (_error != null) {
      return BrandEmpty(
        icon: Icons.cloud_off_rounded,
        title: 'تعذر تحميل النقاط',
        subtitle: _error,
        actionText: 'إعادة المحاولة',
        onAction: () {
          setState(() => _loading = true);
          _load();
        },
      );
    }

    final history = _list('history');
    final requests = _list('requests');
    final open = _openRequest;

    return RefreshIndicator(
      color: BrandColors.crimson,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          _buildHero(),
          const SizedBox(height: 16),
          _buildTierCard(),
          if (_num(_data['expiringPoints']) > 0) ...[
            const SizedBox(height: 12),
            BrandNote(
              '${brandMoney(_num(_data['expiringPoints']).floor())} نقطة تنتهي صلاحيتها في ${_date(_data['expiringDate'])}. استبدلها قبل هذا التاريخ.',
              tone: BrandTone.warn,
              icon: Icons.schedule_rounded,
            ),
          ],
          if (open != null) ...[
            const SizedBox(height: 12),
            _buildRequestCard(open, prominent: true),
          ],
          const SizedBox(height: 12),
          _buildHowItWorks(),
          const SizedBox(height: 20),
          BrandTabs(
            labels: const ['سجل النقاط', 'طلبات الاستبدال'],
            index: _tab,
            counts: [history.length, requests.length],
            onTap: (i) => setState(() => _tab = i),
          ),
          const SizedBox(height: 12),
          if (_tab == 0)
            if (history.isEmpty)
              const BrandEmpty(
                icon: Icons.stars_rounded,
                title: 'لا توجد حركات نقاط بعد',
                subtitle: 'ستظهر هنا النقاط التي تكسبها مع كل تحصيل.',
              )
            else
              ...history.map(_buildHistoryRow)
          else if (requests.isEmpty)
            const BrandEmpty(
              icon: Icons.local_offer_outlined,
              title: 'لا توجد طلبات استبدال',
              subtitle: 'عند استبدال نقاطك بخصم سيظهر الطلب هنا.',
            )
          else
            ...requests.map((r) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _buildRequestCard(r),
                )),
        ],
      ),
    );
  }

  Widget _buildHero() {
    final int whole = _balance.floor();
    final num worth = _redeemPct(_maxRedeemable);
    return BrandHero(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('رصيد النقاط', style: TextStyle(fontSize: 13, color: Colors.white.withOpacity(0.8))),
              const Spacer(),
              if (_tier != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: BrandColors.gold, borderRadius: BorderRadius.circular(99)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.workspace_premium_rounded, size: 14, color: BrandColors.crimsonInk),
                      const SizedBox(width: 4),
                      Text('${_tier!['nameAr']}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: BrandColors.crimsonInk)),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(brandMoney(whole),
                  style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w800, color: Colors.white, height: 1.1)),
              const SizedBox(width: 6),
              Text('نقطة', style: TextStyle(fontSize: 15, color: Colors.white.withOpacity(0.8))),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: BrandHeroStat('تساوي الآن', worth > 0 ? 'خصم ${_pct(worth)}' : '—')),
              const SizedBox(width: 8),
              Expanded(child: BrandHeroStat('تحصيل آخر 12 شهر', '${brandMoney(_num(_data['yearCollection']).round())} ج.م')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTierCard() {
    final tiers = _list('tiers');
    final next = _nextTier;
    final num year = _num(_data['yearCollection']);
    final num curMin = _num(_tier?['minYearCollection']);
    double progress = 1;
    if (next != null) {
      final num span = _num(next['minYearCollection']) - curMin;
      progress = span <= 0 ? 0 : ((year - curMin) / span).clamp(0, 1).toDouble();
    }

    return BrandCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('مستواك', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: BrandColors.ink)),
              const Spacer(),
              Text(_tier != null ? 'خصم ${_pct(_tierPct)} لكل ${brandMoney(_step)} نقطة' : '',
                  style: TextStyle(fontSize: 12, color: BrandColors.ink60)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (int i = 0; i < tiers.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: _tierBox(tiers[i])),
              ],
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: BrandColors.crimson.withOpacity(0.08),
              valueColor: const AlwaysStoppedAnimation(BrandColors.crimson),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            next != null
                ? 'باقي ${brandMoney(_num(next['remainingValue']).round())} ج.م تحصيل خلال 12 شهرًا للوصول إلى المستوى ${next['nameAr']}'
                : 'أنت في أعلى مستوى. استمر في التحصيل للحفاظ عليه.',
            style: TextStyle(fontSize: 12, color: BrandColors.ink60, height: 1.6),
          ),
        ],
      ),
    );
  }

  Widget _tierBox(Map<String, dynamic> t) {
    final bool current = t['code'] == _tier?['code'];
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: current ? BrandColors.crimson : BrandColors.background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Icon(Icons.workspace_premium_rounded, size: 20, color: current ? BrandColors.gold : BrandColors.ink40),
          const SizedBox(height: 4),
          Text('${t['nameAr']}',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: current ? Colors.white : BrandColors.ink)),
          Text('خصم ${_pct(_num(t['discountPct']))}',
              style: TextStyle(fontSize: 11, color: current ? Colors.white.withOpacity(0.8) : BrandColors.ink60)),
          if (t['maxDiscountPct'] != null)
            Text('حتى ${_pct(_num(t['maxDiscountPct']))}',
                style: TextStyle(fontSize: 10, color: current ? Colors.white.withOpacity(0.7) : BrandColors.ink40)),
        ],
      ),
    );
  }

  Widget _buildHowItWorks() {
    final num perPoint = _num(_data['amountPerPoint']);
    final num months = _num(_data['expiryMonths']);
    final num fullDays = _num(_data['fullPointsDays']) == 0 ? 7 : _num(_data['fullPointsDays']);
    final num halfDays = _num(_data['halfPointsDays']) == 0 ? 14 : _num(_data['halfPointsDays']);
    final num halfPct = _num(_data['halfPointsPct']) == 0 ? 50 : _num(_data['halfPointsPct']);
    final String partial = halfPct == 50 ? 'نصف النقاط' : '${brandMoney(halfPct)}% من النقاط';
    Widget row(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: BrandColors.crimson),
              const SizedBox(width: 10),
              Expanded(child: Text(text, style: TextStyle(fontSize: 13, color: BrandColors.ink80, height: 1.6))),
            ],
          ),
        );
    return BrandCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('كيف تعمل النقاط', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: BrandColors.ink)),
          row(Icons.payments_outlined, 'تكسب نقطة واحدة عن كل ${brandMoney(perPoint)} ج.م تسددها.'),
          row(Icons.bolt_rounded,
              'السداد خلال ${brandMoney(fullDays)} أيام من تاريخ الفاتورة يكسب النقاط كاملة.'),
          row(Icons.hourglass_bottom_rounded,
              'السداد خلال ${brandMoney(halfDays)} يومًا يكسب $partial، وبعد ذلك لا تُحتسب نقاط.'),
          row(Icons.receipt_long_outlined, 'كل سداد يُحتسب على أقدم فاتورة غير مسددة أولًا.'),
          row(Icons.local_offer_outlined,
              'استبدل من ${brandMoney(_step)} نقطة'
              '${_maxPerRequest != null ? ' إلى ${brandMoney(_maxPerRequest!)} نقطة في الطلب' : ''}'
              ' بخصم على فاتورتك القادمة حسب مستواك، ولا يُصرف الخصم نقدًا.'),
          row(Icons.schedule_rounded, 'النقاط صالحة لمدة ${brandMoney(months)} شهرًا من تاريخ التحصيل.'),
        ],
      ),
    );
  }

  Widget _buildRequestCard(Map<String, dynamic> r, {bool prominent = false}) {
    final String status = '${r['status']}';
    final BrandTone tone = switch (status) {
      'PENDING' => BrandTone.warn,
      'APPROVED' => BrandTone.ok,
      'USED' => BrandTone.blue,
      _ => BrandTone.grey,
    };
    return BrandCard(
      highlight: prominent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              BrandIconBox(Icons.local_offer_outlined, tone: tone, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('خصم ${_pct(_num(r['discountPct']))}',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: BrandColors.ink)),
                    Text('${brandMoney(_num(r['points']))} نقطة · ${_date(r['requestDate'])}',
                        style: TextStyle(fontSize: 12, color: BrandColors.ink60)),
                  ],
                ),
              ),
              BrandChip('${r['statusAr'] ?? ''}', tone: tone),
            ],
          ),
          if (status == 'APPROVED') ...[
            const SizedBox(height: 10),
            const BrandNote('تمت الموافقة. سيُطبق الخصم على فاتورتك القادمة.', tone: BrandTone.ok, icon: Icons.check_circle_outline_rounded),
          ],
          if (status == 'USED' && r['invoiceNumber'] != null) ...[
            const SizedBox(height: 8),
            Text(
              'تم الخصم على الفاتورة ${r['invoiceNumber']}'
              '${r['discountValue'] != null ? ' بقيمة ${brandMoney(_num(r['discountValue']))} ج.م' : ''}',
              style: TextStyle(fontSize: 12, color: BrandColors.ink60),
            ),
          ],
          if (status == 'REJECTED' && (r['rejectReason'] ?? '').toString().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('سبب الرفض: ${r['rejectReason']}', style: TextStyle(fontSize: 12, color: BrandColors.ink60)),
          ],
          if (status == 'PENDING' && _data['isOwner'] == true) ...[
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: BrandButton('إلغاء الطلب', secondary: true, small: true, onTap: () => _cancelRequest(r)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHistoryRow(Map<String, dynamic> h) {
    final num pts = _num(h['points']);
    final bool plus = pts > 0;
    final String type = '${h['type']}';
    final IconData icon = switch (type) {
      'EARN' || 'RETURN_CANCEL' => Icons.payments_outlined,
      'RETURN' || 'EARN_CANCEL' => Icons.assignment_return_outlined,
      'REDEEM' || 'REDEEM_REFUND' => Icons.local_offer_outlined,
      'EXPIRE' => Icons.schedule_rounded,
      _ => Icons.tune_rounded,
    };
    final List<String> sub = [
      _date(h['date']),
      if (h['documentNumber'] != null && type != 'REDEEM' && type != 'REDEEM_REFUND') 'مستند ${h['documentNumber']}',
      if (h['baseValue'] != null) '${brandMoney(_num(h['baseValue']))} ج.م',
    ];

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          BrandIconBox(icon, tone: plus ? BrandTone.ok : BrandTone.grey, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${h['typeAr'] ?? ''}',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: BrandColors.ink)),
                Text(sub.where((s) => s.isNotEmpty).join(' · '),
                    style: TextStyle(fontSize: 12, color: BrandColors.ink60)),
                if (type == 'EARN' && (h['notes'] ?? '').toString().isNotEmpty)
                  Text('${h['notes']}', style: TextStyle(fontSize: 11, color: BrandColors.ink60, height: 1.5)),
                if (plus && h['expiryDate'] != null)
                  Text('صالحة حتى ${_date(h['expiryDate'])}', style: TextStyle(fontSize: 11, color: BrandColors.ink40)),
              ],
            ),
          ),
          Text(
            '${plus ? '+' : pts < 0 ? '−' : ''}${brandMoney(pts.abs())}',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: plus ? const Color(0xFF2E7D32) : BrandColors.crimson,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar() {
    final bool canRedeem = _data['canRedeem'] == true;
    final bool enough = _maxRedeemable >= _step;
    String? hint;
    if (_data['isOwner'] != true) {
      hint = 'استبدال النقاط متاح لصاحب الحساب فقط.';
    } else if (!canRedeem && _openRequest != null) {
      hint = 'لديك طلب استبدال قيد التنفيذ.';
    } else if (!enough) {
      hint = 'تحتاج ${brandMoney(_step)} نقطة على الأقل للاستبدال.';
    }

    return BrandBottomPanel(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hint != null) ...[
            Text(hint, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: BrandColors.ink60)),
            const SizedBox(height: 8),
          ],
          BrandButton(
            'استبدال النقاط بخصم',
            icon: Icons.local_offer_outlined,
            onTap: canRedeem && enough ? _openRedeemSheet : null,
          ),
        ],
      ),
    );
  }
}
