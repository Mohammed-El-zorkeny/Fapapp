import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:pin_code_fields/pin_code_fields.dart';
import '../utils/app_colors.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';
import '../utils/auth_theme.dart';
import 'home_screen.dart';
import 'salesman_dashboard_screen.dart';
import 'manstock_dashboard_screen.dart';
import 'admin_dashboard_screen.dart';
import '../services/notification_service.dart';
import '../utils/user_session.dart';

class OtpScreen extends StatefulWidget {
  final String phoneNumber;

  const OtpScreen({super.key, required this.phoneNumber});

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _otpController = TextEditingController();
  final StreamController<ErrorAnimationType> _errorController =
      StreamController<ErrorAnimationType>();
  final _apiService = ApiService();
  bool _isLoading = false;
  Timer? _timer;
  int _start = 180;

  Future<void> _verifyOtp() async {
    if (_otpController.text.length != 6) {
      _errorController.add(ErrorAnimationType.shake);
      return;
    }

    setState(() => _isLoading = true);

    final result = await _apiService.verifyOtp(
      widget.phoneNumber,
      _otpController.text,
    );

    setState(() => _isLoading = false);

    if (result['success']) {
      final responseData = result['data'] ?? result;

      final storage = StorageService();
      await storage.saveToken(
        responseData['token'] ??
            'auth_token_${DateTime.now().millisecondsSinceEpoch}',
      );

      final userType =
          responseData['userType'] ?? responseData['type'] ?? 'CUSTOMER';
      await storage.saveUserType(userType);

      await storage.saveUserData({
        'phoneNumber': widget.phoneNumber,
        'nameArabic':
            responseData['nameArabic'] ?? responseData['nameAr'] ?? 'مستخدم',
        'nameEnglish':
            responseData['nameEnglish'] ?? responseData['nameEn'] ?? 'User',
        'userId': responseData['userId'] ?? responseData['id'],
        'code': responseData['code'],
        'type': userType,
        'isVerified': true,
        'email': responseData['email'],
        'locationLink': responseData['locationLink'],
        'governorate': responseData['governorate'],
        'district': responseData['district'],
        'fullAddress': responseData['fullAddress'],
        'evaluation': responseData['evaluation'],
        'balance': responseData['balance'],
        'address': responseData['address'],
        'canViewPrices': responseData['canViewPrices'],
        // Storekeeper Permissions
        'canAccessStockApp': responseData['canAccessStockApp'],
        'canPurchaseDelivery': responseData['canPurchaseDelivery'],
        'canReturnDelivery': responseData['canReturnDelivery'],
        'canStockCount': responseData['canStockCount'],
        'canViewItemCard': responseData['canViewItemCard'],
        'canChangeLocation': responseData['canChangeLocation'],
        'canReviewDeliveryInvoices': responseData['canReviewDeliveryInvoices'],
        'canPrepareOrders': responseData['canPrepareOrders'],
      });

      await UserSession.instance.load();

      final userId = responseData['userId'] ?? responseData['id'];
      if (userId != null) {
        NotificationService().registerNotification(
          userId is int ? userId : int.parse(userId.toString()),
        );
      }

      if (!mounted) return;

      Widget nextScreen;
      if (userType == 'ADMIN') {
        nextScreen = const AdminDashboardScreen();
      } else if (userType == 'SALESMAN') {
        nextScreen = const SalesmanDashboardScreen();
      } else if (userType == 'MANSTOCK') {
        nextScreen = const ManstockDashboardScreen();
      } else {
        nextScreen = const HomeScreen();
      }

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => nextScreen),
        (route) => false,
      );
    } else {
      if (!mounted) return;
      _errorController.add(ErrorAnimationType.shake);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result['message']),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    startTimer();
  }

  void startTimer() {
    _start = 180;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_start == 0)
        setState(() => timer.cancel());
      else
        setState(() => _start--);
    });
  }

  String get timerText {
    int minutes = (_start / 60).floor();
    int seconds = _start % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _timer?.cancel();
    _errorController.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isSmallScreen = MediaQuery.of(context).size.height < 700;
    final String shownPhone = widget.phoneNumber.length >= 11
        ? widget.phoneNumber.replaceRange(7, 11, '****')
        : widget.phoneNumber;

    return Scaffold(
      backgroundColor: AuthColors.background,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            children: [
              // Back button + title
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                child: Row(
                  children: [
                    const AuthBackButton(),
                    const SizedBox(width: 12),
                    const Text('كود التحقق', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AuthColors.ink)),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    children: [
                      SizedBox(height: isSmallScreen ? 16 : 28),
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: AuthColors.softShadow,
                        ),
                        child: const Icon(Icons.lock_outline_rounded, color: AuthColors.crimson, size: 32),
                      ).animate().scale(duration: 500.ms, curve: Curves.easeOutBack, begin: const Offset(0.85, 0.85)),
                      const SizedBox(height: 20),
                      const Text(
                        'أدخل كود التحقق',
                        style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AuthColors.ink),
                      ),
                      const SizedBox(height: 4),
                      Text('أرسلنا كودًا من 6 أرقام إلى', style: TextStyle(fontSize: 14, color: AuthColors.ink60)),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            shownPhone,
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AuthColors.ink, letterSpacing: 0.8),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: () => Navigator.pop(context),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: AuthColors.crimson.withOpacity(0.05),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: const Text('تعديل', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AuthColors.crimson)),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: isSmallScreen ? 20 : 28),

                      // 6-digit code
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: PinCodeTextField(
                          appContext: context,
                          length: 6,
                          controller: _otpController,
                          errorTextDirection: TextDirection.ltr,
                          animationType: AnimationType.fade,
                          autoFocus: true,
                          errorAnimationController: _errorController,
                          cursorColor: AuthColors.crimson,
                          textStyle: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AuthColors.ink),
                          pinTheme: PinTheme(
                            shape: PinCodeFieldShape.box,
                            borderRadius: BorderRadius.circular(14),
                            fieldHeight: isSmallScreen ? 50 : 56,
                            fieldWidth: isSmallScreen ? 44 : 48,
                            activeFillColor: Colors.white,
                            inactiveFillColor: Colors.white,
                            selectedFillColor: Colors.white,
                            activeColor: AuthColors.crimson.withOpacity(0.35),
                            inactiveColor: AuthColors.line,
                            selectedColor: AuthColors.crimson,
                            borderWidth: 1.5,
                          ),
                          enableActiveFill: true,
                          keyboardType: TextInputType.number,
                          onCompleted: (v) {},
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Resend: countdown, then a link
                      _start > 0
                          ? Text.rich(
                              TextSpan(
                                text: 'إعادة إرسال الكود بعد ',
                                style: TextStyle(fontSize: 13, color: AuthColors.ink60),
                                children: [
                                  TextSpan(
                                    text: timerText,
                                    style: const TextStyle(fontWeight: FontWeight.w800, color: AuthColors.ink),
                                  ),
                                ],
                              ),
                            )
                          : TextButton(
                              onPressed: () => startTimer(),
                              child: const Text(
                                'إعادة إرسال الكود',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AuthColors.crimson),
                              ),
                            ),
                      SizedBox(height: isSmallScreen ? 24 : 32),
                      AuthPrimaryButton(
                        text: 'تأكيد',
                        icon: Icons.check_rounded,
                        onPressed: _verifyOtp,
                        isLoading: _isLoading,
                      ),
                      const SizedBox(height: 24),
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
}