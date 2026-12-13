import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../utils/app_colors.dart';
import '../services/api_service.dart';
import '../utils/auth_theme.dart';
import 'register_screen.dart';
import 'otp_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  bool _isLoading = false;

  final _apiService = ApiService();

  Future<void> _handleLogin() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);

      final result = await _apiService.requestOtp(_phoneController.text);

      setState(() => _isLoading = false);

      if (result['success']) {
        if (!mounted) return;
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => OtpScreen(phoneNumber: _phoneController.text),
          ),
        );
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message']),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Directionality(
          textDirection: TextDirection.rtl,
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      children: [
                        _buildHeader(context),
                        Expanded(
                          child: Transform.translate(
                            offset: const Offset(0, -28),
                            child: _buildCard(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  // Crimson header: logo, brand name, gold line, tagline
  Widget _buildHeader(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(gradient: AuthColors.header),
      padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 24, bottom: 76),
      child: Stack(
        alignment: Alignment.topCenter,
        clipBehavior: Clip.none,
        children: [
          const Positioned(top: -64, child: AuthRings(size: 340)),
          Column(
            children: [
              const AuthLogoTile(size: 96)
                  .animate()
                  .scale(duration: 600.ms, curve: Curves.easeOutBack, begin: const Offset(0.85, 0.85)),
              const SizedBox(height: 16),
              const Text(
                kBrandName,
                textDirection: TextDirection.ltr,
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: 0.5),
              ),
              const SizedBox(height: 10),
              const AuthGoldLine(),
              const SizedBox(height: 10),
              Text(
                'قطع غيار أصلية لعملاء الجملة',
                style: TextStyle(fontSize: 13, color: Colors.white.withOpacity(0.78)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // White card with the form, the app features and the footer
  Widget _buildCard() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        boxShadow: [
          BoxShadow(color: AuthColors.crimsonDeep.withOpacity(0.08), blurRadius: 30, offset: const Offset(0, -10)),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'تسجيل الدخول',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AuthColors.ink),
            ),
            const SizedBox(height: 4),
            Text(
              'أدخل رقم هاتفك المسجّل لدينا وسنرسل لك كود التحقق',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AuthColors.ink60, height: 1.7),
            ),
            const SizedBox(height: 20),
            const AuthLabel('رقم الهاتف'),
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: 0.5, color: AuthColors.ink),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'يرجى إدخال رقم الهاتف' : null,
              decoration: authInputDecoration(
                hint: 'ادخل رقم هاتفك',
                icon: Icons.phone_in_talk_outlined,
                fillColor: AuthColors.background,
              ),
            ),
            const SizedBox(height: 20),
            AuthPrimaryButton(
              text: 'إرسال كود التحقق',
              icon: Icons.arrow_back_ios_new_rounded,
              onPressed: _handleLogin,
              isLoading: _isLoading,
            ),
            const SizedBox(height: 14),
            Center(
              child: GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (c) => const RegisterScreen()),
                ),
                child: Text.rich(
                  TextSpan(
                    text: 'ليس لديك حساب؟ ',
                    style: TextStyle(fontSize: 13, color: AuthColors.ink60),
                    children: const [
                      TextSpan(
                        text: 'إنشاء حساب جديد',
                        style: TextStyle(color: AuthColors.crimson, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Divider(height: 1, color: AuthColors.line),
            const SizedBox(height: 20),
            Row(
              children: [
                _feature(Icons.local_offer_outlined, 'أسعار الجملة'),
                _feature(Icons.local_shipping_outlined, 'تتبع طلباتك'),
                _feature(Icons.account_balance_outlined, 'كشف حسابك'),
              ],
            ),
            const Spacer(),
            const SizedBox(height: 20),
            Text(
              'Powered by LockSys',
              textAlign: TextAlign.center,
              textDirection: TextDirection.ltr,
              style: TextStyle(fontSize: 11, color: AuthColors.ink40, letterSpacing: 0.3),
            ),
          ],
        ),
      ),
    );
  }

  Widget _feature(IconData icon, String label) {
    return Expanded(
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              boxShadow: AuthColors.softShadow,
            ),
            child: Icon(icon, color: AuthColors.crimson, size: 22),
          ),
          const SizedBox(height: 8),
          Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AuthColors.ink80)),
        ],
      ),
    );
  }
}