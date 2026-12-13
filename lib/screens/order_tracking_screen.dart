import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../utils/auth_theme.dart';
import '../widgets/brand_widgets.dart';
import '../services/api_service.dart';

class OrderTrackingScreen extends StatefulWidget {
  final int orderId;
  final String? invoiceNumber;

  const OrderTrackingScreen({
    super.key,
    required this.orderId,
    this.invoiceNumber,
  });

  @override
  State<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends State<OrderTrackingScreen> {
  final ApiService _apiService = ApiService();
  bool _isLoading = true;
  String? _errorMessage;
  List<dynamic> _steps = [];
  String _currentStatus = '';
  int _currentStep = 0;
  int _totalSteps = 0;

  @override
  void initState() {
    super.initState();
    _loadTrackingData();
  }

  Future<void> _loadTrackingData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await _apiService.getOrderStatusSteps(widget.orderId);
      if (mounted) {
        setState(() {
          _isLoading = false;
          if (result['success']) {
            final data = result['data'];
            _steps = data['steps'] ?? [];
            _currentStatus = data['currentStatus'] ?? '';
            _currentStep = data['currentStep'] ?? 0;
            _totalSteps = data['totalSteps'] ?? 0;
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

  IconData _getStepIconByCode(String code) {
    switch (code) {
      case 'NEW':
        return Icons.add_circle_outline;
      case 'SEND':
        return Icons.send_outlined;
      case 'RECEIVED':
        return Icons.inbox_outlined;
      case 'IN_PROGRESS':
        return Icons.autorenew;
      case 'SEND_TO_CLIENT':
        return Icons.person_outline;
      case 'ANSWERED_BY_CLIENT':
        return Icons.thumb_up_outlined;
      case 'INVOICED':
        return Icons.receipt_outlined;
      case 'IN_PROGRESS_STOCK':
        return Icons.inventory_outlined;
      case 'DONE_STOCK':
        return Icons.check_box_outlined;
      case 'WAITING_DELIVERY_DATE':
        return Icons.calendar_today_outlined;
      case 'ORDER_WAY':
        return Icons.local_shipping_outlined;
      case 'CUSTOMER_ORDER_RECEIVED':
        return Icons.handshake_outlined;
      default:
        return Icons.circle_outlined;
    }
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
                title: 'تتبع الطلب',
                subtitle: widget.invoiceNumber ?? 'طلب #${widget.orderId}',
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
        title: 'تعذّر تحميل حالة الطلب',
        subtitle: _errorMessage,
        actionText: 'إعادة المحاولة',
        onAction: _loadTrackingData,
      );
    }

    return RefreshIndicator(
      onRefresh: _loadTrackingData,
      color: BrandColors.crimson,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          _buildProgressCard(),
          const SizedBox(height: 16),
          _buildStepsTimeline(),
        ],
      ),
    );
  }

  Widget _buildProgressCard() {
    final double progress = _totalSteps > 0 ? (_currentStep / _totalSteps).clamp(0.0, 1.0) : 0;
    String currentTitle = _currentStatus;
    for (var step in _steps) {
      if (step['state'] == 'current') {
        currentTitle = (step['description'] ?? _currentStatus).toString();
        break;
      }
    }

    return BrandHero(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('الحالة الحالية', style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.72))),
          const SizedBox(height: 2),
          Text(currentTitle.isEmpty ? '—' : currentTitle,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Stack(
              children: [
                Container(height: 6, color: Colors.white.withOpacity(0.2)),
                FractionallySizedBox(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: progress,
                  child: Container(
                    height: 6,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(colors: [Color(0xFFC9A35E), Color(0xFFF2D49A)]),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text('المرحلة $_currentStep من $_totalSteps',
              style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.8))),
        ],
      ),
    ).animate().fadeIn(duration: 300.ms);
  }

  Widget _buildStepsTimeline() {
    return BrandCard(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 4),
      child: Column(
        children: List.generate(_steps.length, (index) {
          final step = Map<String, dynamic>.from(_steps[index] as Map);
          final String state = (step['state'] ?? 'pending').toString();
          return _buildTimelineStep(step, state, index == _steps.length - 1, index);
        }),
      ),
    );
  }

  Widget _buildTimelineStep(Map<String, dynamic> step, String state, bool isLast, int index) {
    const Color ok = Color(0xFF2F7D52);
    final String description = (step['description'] ?? '').toString();
    final String date = (step['date'] ?? step['actionDate'] ?? '').toString();
    final bool done = state == 'done';
    final bool current = state == 'current';

    final Color dotColor = done ? ok : (current ? BrandColors.crimson : Colors.white);
    final Color lineColor = done ? ok : const Color(0xFFE5DEDF);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 24,
            child: Column(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: done || current ? dotColor : const Color(0xFFE5DEDF), width: 2),
                    boxShadow: current ? [BoxShadow(color: BrandColors.crimson.withOpacity(0.18), spreadRadius: 5)] : null,
                  ),
                  child: done
                      ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
                      : Icon(_getStepIconByCode((step['code'] ?? '').toString()), size: 12, color: current ? Colors.white : Colors.transparent),
                ),
                if (!isLast) Expanded(child: Container(width: 2, color: lineColor)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    description,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: current ? BrandColors.crimson : (done ? BrandColors.ink : BrandColors.ink40),
                    ),
                  ),
                  if (current)
                    Text('جاري حاليًا', style: TextStyle(fontSize: 11, color: BrandColors.ink60))
                  else if (done && date.isNotEmpty)
                    Text(date, style: TextStyle(fontSize: 11, color: BrandColors.ink60)),
                ],
              ),
            ),
          ),
        ],
      ),
    ).animate().fadeIn(delay: (index * 40).ms, duration: 250.ms);
  }
}