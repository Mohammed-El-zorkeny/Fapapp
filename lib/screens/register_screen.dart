import 'package:flutter/material.dart';
import '../utils/auth_theme.dart';
import 'success_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  String? _selectedCity;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AuthColors.background,
      body: SafeArea(
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            children: [
              // Back button + title
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                child: Row(
                  children: const [
                    AuthBackButton(),
                    SizedBox(width: 12),
                    Text('إنشاء حساب', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AuthColors.ink)),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 20),
                      const Text(
                        'انضم إلينا',
                        style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AuthColors.ink),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'املأ بياناتك وسنتواصل معك لتفعيل حسابك',
                        style: TextStyle(fontSize: 14, color: AuthColors.ink60),
                      ),
                      const SizedBox(height: 28),

                      const AuthLabel('اسم العميل أو المنشأة'),
                      TextFormField(
                        controller: _nameController,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AuthColors.ink),
                        decoration: authInputDecoration(hint: 'محمد أحمد علي', icon: Icons.person_outline),
                      ),
                      const SizedBox(height: 16),

                      const AuthLabel('رقم الهاتف'),
                      TextFormField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AuthColors.ink, letterSpacing: 0.5),
                        decoration: authInputDecoration(hint: 'ادخل رقم هاتفك', icon: Icons.phone_android_outlined),
                      ),
                      const SizedBox(height: 16),

                      const AuthLabel('المحافظة'),
                      DropdownButtonFormField<String>(
                        value: _selectedCity,
                        icon: Icon(Icons.keyboard_arrow_down_rounded, color: AuthColors.ink40),
                        borderRadius: BorderRadius.circular(16),
                        dropdownColor: Colors.white,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AuthColors.ink),
                        items: ['القاهرة', 'الجيزة', 'الإسكندرية']
                            .map((city) => DropdownMenuItem(value: city, child: Text(city)))
                            .toList(),
                        onChanged: (val) => setState(() => _selectedCity = val),
                        decoration: authInputDecoration(hint: 'اختر المحافظة').copyWith(
                          prefixIcon: const Icon(Icons.location_on_outlined, color: AuthColors.crimson, size: 22),
                        ),
                      ),
                      const SizedBox(height: 32),

                      AuthPrimaryButton(
                        text: 'إنشاء الحساب',
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (c) => const SuccessScreen()),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Center(
                        child: GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: Text.rich(
                            TextSpan(
                              text: 'لديك حساب بالفعل؟ ',
                              style: TextStyle(fontSize: 13, color: AuthColors.ink60),
                              children: const [
                                TextSpan(
                                  text: 'تسجيل الدخول',
                                  style: TextStyle(color: AuthColors.crimson, fontWeight: FontWeight.w800),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 32),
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