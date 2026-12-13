import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart' as intl;
import '../services/storage_service.dart';
import '../services/api_service.dart';
import '../utils/auth_theme.dart';
import '../widgets/brand_widgets.dart';

class StatementScreen extends StatefulWidget {
  const StatementScreen({super.key});

  @override
  State<StatementScreen> createState() => _StatementScreenState();
}

class _StatementScreenState extends State<StatementScreen> {
  final ApiService _apiService = ApiService();
  final StorageService _storageService = StorageService();

  int? _currentCustomerId;

  DateTime _startDate = DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime _endDate = DateTime(DateTime.now().year, DateTime.now().month + 1, 0);

  List<Map<String, dynamic>> _statementData = [];
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadUserAndFetch();
  }

  Future<void> _loadUserAndFetch() async {
    final userData = await _storageService.getUserData();
    if (userData != null) {
      setState(() {
        _currentCustomerId = int.tryParse(userData['userId']?.toString() ?? '');
      });
      if (_currentCustomerId != null) {
        _fetchStatement();
      }
    }
  }

  Future<void> _fetchStatement() async {
    if (_currentCustomerId == null) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _statementData = [];
    });

    final dateFormat = intl.DateFormat('dd-MM-yyyy');
    final result = await _apiService.getCustomerStatement(
      customerId: _currentCustomerId!,
      startDate: dateFormat.format(_startDate),
      endDate: dateFormat.format(_endDate),
    );

    if (mounted) {
      setState(() {
        _isLoading = false;
        if (result['success']) {
          _statementData = List<Map<String, dynamic>>.from(result['data']);
        } else {
          _errorMessage = result['message'];
        }
      });
    }
  }

  double get _balance {
    if (_statementData.isEmpty) return 0.0;
    return (_statementData.last['netBalance'] as num?)?.toDouble() ?? 0.0;
  }

  bool get _isDebitBalance => _balance > 0;

  String _formatDate(DateTime date) {
    return "${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}";
  }

  double get _totalDebit {
    double total = 0;
    for (var t in _statementData) {
      total += (t['debitAmount'] as num?)?.toDouble() ?? 0;
    }
    return total;
  }

  double get _totalCredit {
    double total = 0;
    for (var t in _statementData) {
      total += (t['creditAmount'] as num?)?.toDouble() ?? 0;
    }
    return total;
  }

  void _openDateFilterSheet() {
    DateTime tempStart = _startDate;
    DateTime tempEnd = _endDate;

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
                initialDate: start ? tempStart : tempEnd,
                firstDate: DateTime(2020),
                lastDate: DateTime(DateTime.now().year + 1),
                locale: const Locale('ar'),
              );
              if (picked != null) setSheetState(() => start ? tempStart = picked : tempEnd = picked);
            }

            return Container(
              padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.of(context).padding.bottom + 20),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Directionality(
                textDirection: ui.TextDirection.rtl,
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
                    const Text('تحديد الفترة الزمنية',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: BrandColors.ink)),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(child: _buildSheetDatePicker(label: 'من تاريخ', value: tempStart, onTap: () => pick(true))),
                        const SizedBox(width: 8),
                        Expanded(child: _buildSheetDatePicker(label: 'إلى تاريخ', value: tempEnd, onTap: () => pick(false))),
                      ],
                    ),
                    const SizedBox(height: 20),
                    BrandButton(
                      'عرض الكشف',
                      icon: Icons.search_rounded,
                      onTap: () {
                        setState(() {
                          _startDate = tempStart;
                          _endDate = tempEnd;
                        });
                        Navigator.pop(context);
                        _fetchStatement();
                      },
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BrandColors.background,
      body: SafeArea(
        child: Directionality(
          textDirection: ui.TextDirection.rtl,
          child: Column(
            children: [
              BrandHeader(
                title: 'كشف الحساب',
                subtitle: '${_formatDate(_startDate)} – ${_formatDate(_endDate)}',
                actions: [
                  BrandTile(
                    onTap: _openDateFilterSheet,
                    child: const Icon(Icons.event_outlined, color: BrandColors.crimson, size: 22),
                  ),
                ],
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _fetchStatement,
                  color: BrandColors.crimson,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                    children: [
                      _buildBalanceCard(),
                      const SizedBox(height: 20),
                      BrandSection(
                        'تفاصيل العمليات',
                        trailing: _isLoading
                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: BrandColors.crimson))
                            : (_statementData.isNotEmpty ? BrandChip('${_statementData.length} عملية', tone: BrandTone.grey) : null),
                      ),
                      const SizedBox(height: 12),
                      _buildTransactionsList(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBalanceCard() {
    final bool isDebit = _isDebitBalance;
    return BrandHero(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('الرصيد الحالي', style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.72))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.16), borderRadius: BorderRadius.circular(99)),
                child: Text(isDebit ? 'عليك' : 'لك',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: brandMoney(_balance.abs()), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
              TextSpan(text: '  ج.م', style: TextStyle(fontSize: 13, color: Colors.white.withOpacity(0.75))),
            ]),
            style: const TextStyle(color: Colors.white),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: BrandHeroStat('مدين', brandMoney(_totalDebit))),
              const SizedBox(width: 8),
              Expanded(child: BrandHeroStat('دائن', brandMoney(_totalCredit))),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(duration: 300.ms);
  }

  Widget _buildTransactionsList() {
    if (_isLoading) return const SizedBox(height: 120);

    if (_errorMessage != null) {
      return BrandEmpty(
        icon: Icons.error_outline_rounded,
        title: 'تعذّر تحميل كشف الحساب',
        subtitle: _errorMessage,
        actionText: 'إعادة المحاولة',
        onAction: _fetchStatement,
      );
    }

    if (_statementData.isEmpty) {
      return BrandEmpty(
        icon: Icons.account_balance_wallet_outlined,
        title: _currentCustomerId == null ? 'يرجى تسجيل الدخول لعرض كشف الحساب' : 'لا توجد بيانات للفترة المحددة',
        actionText: _currentCustomerId == null ? null : 'تغيير الفترة الزمنية',
        onAction: _currentCustomerId == null ? null : _openDateFilterSheet,
      );
    }

    return BrandCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Column(
        children: List.generate(_statementData.length, (index) {
          return _buildTransactionRow(_statementData[index], index, isLast: index == _statementData.length - 1);
        }),
      ),
    );
  }

  Widget _buildTransactionRow(Map<String, dynamic> transaction, int index, {required bool isLast}) {
    final double debit = (transaction['debitAmount'] as num?)?.toDouble() ?? 0.0;
    final double credit = (transaction['creditAmount'] as num?)?.toDouble() ?? 0.0;
    final double amount = debit > 0 ? debit : credit;
    final String description = (transaction['descriptionAr'] ?? '').toString();
    final bool isOpening = description == 'رصيد افتتاحي';
    final num? runningBalance = transaction['netBalance'] as num?;
    final String date = (transaction['transDate'] ?? '').toString();

    final BrandTone tone = isOpening ? BrandTone.grey : (credit > 0 ? BrandTone.ok : BrandTone.crimson);
    final IconData icon = isOpening
        ? Icons.account_balance_wallet_outlined
        : (credit > 0 ? Icons.payments_outlined : Icons.receipt_long_outlined);
    final Color amountColor = isOpening
        ? BrandColors.ink
        : (credit > 0 ? const Color(0xFF2F7D52) : BrandColors.crimson);

    final String subtitle = [
      if (date.isNotEmpty) date,
      if (runningBalance != null && !isOpening) 'رصيد ${brandMoney(runningBalance.abs())}',
    ].join(' · ');

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: isLast ? null : Border(bottom: BorderSide(color: BrandColors.line)),
      ),
      child: Row(
        children: [
          BrandIconBox(icon, tone: tone, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(description, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: BrandColors.ink)),
                if (subtitle.isNotEmpty) Text(subtitle, style: TextStyle(fontSize: 11, color: BrandColors.ink60)),
              ],
            ),
          ),
          Text(
            isOpening ? brandMoney(amount) : '${credit > 0 ? '−' : '+'}${brandMoney(amount)}',
            textDirection: ui.TextDirection.ltr,
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: amountColor),
          ),
        ],
      ),
    ).animate().fadeIn(delay: (index * 30).ms, duration: 250.ms);
  }
}