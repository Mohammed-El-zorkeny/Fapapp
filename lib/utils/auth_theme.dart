import 'package:flutter/material.dart';

/// New FAP Auto Parts identity, used by the sign-in screens only
/// (splash, login, OTP, register). The rest of the app keeps [AppColors].
class AuthColors {
  static const Color crimson = Color(0xFF9E1B2A);
  static const Color crimsonDeep = Color(0xFF5E0F19);
  static const Color crimsonInk = Color(0xFF3D0A11);
  static const Color gold = Color(0xFFD9B46F);
  static const Color background = Color(0xFFF6F3F2);
  static const Color ink = Color(0xFF1F1A1B);

  static Color ink80 = ink.withOpacity(0.8);
  static Color ink60 = ink.withOpacity(0.6);
  static Color ink40 = ink.withOpacity(0.4);
  static Color crimson08 = crimson.withOpacity(0.08);
  static Color line = ink.withOpacity(0.07);

  static const LinearGradient header = LinearGradient(
    colors: [crimsonInk, crimsonDeep, crimson],
    stops: [0.0, 0.5, 1.0],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  static List<BoxShadow> softShadow = [
    BoxShadow(color: crimsonDeep.withOpacity(0.10), blurRadius: 16, offset: const Offset(0, 6)),
  ];
}

/// Same palette under a general name, for the redesigned customer screens (home, price lists).
typedef BrandColors = AuthColors;

const String kBrandName = 'FAP Auto Parts';
const String kBrandLogo = 'assets/images/logo.png';

/// White rounded tile holding the FAP logo.
class AuthLogoTile extends StatelessWidget {
  final double size;
  const AuthLogoTile({super.key, this.size = 96});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * 0.29),
        boxShadow: [
          BoxShadow(color: const Color(0xFF140005).withOpacity(0.35), blurRadius: 32, offset: const Offset(0, 16)),
        ],
      ),
      padding: EdgeInsets.all(size * 0.1),
      child: Image.asset(kBrandLogo, fit: BoxFit.contain),
    );
  }
}

/// Thin gold divider under the brand name.
class AuthGoldLine extends StatelessWidget {
  const AuthGoldLine({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 64,
      height: 2,
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [Colors.transparent, AuthColors.gold, Colors.transparent]),
      ),
    );
  }
}

/// Faint concentric rings drawn on the crimson backgrounds.
class AuthRings extends StatelessWidget {
  final double size;
  const AuthRings({super.key, this.size = 340});

  @override
  Widget build(BuildContext context) {
    Widget ring(double s, double opacity) => Container(
          width: s,
          height: s,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withOpacity(opacity)),
          ),
        );
    return IgnorePointer(
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(alignment: Alignment.center, children: [ring(size, 0.09), ring(size * 0.7, 0.12)]),
      ),
    );
  }
}

/// Main crimson action button.
class AuthPrimaryButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;

  const AuthPrimaryButton({super.key, required this.text, this.onPressed, this.isLoading = false, this.icon});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(color: AuthColors.crimson.withOpacity(0.30), blurRadius: 22, offset: const Offset(0, 10)),
          ],
        ),
        child: ElevatedButton(
          onPressed: isLoading ? null : onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: AuthColors.crimson,
            disabledBackgroundColor: AuthColors.crimson.withOpacity(0.7),
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          child: isLoading
              ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
                    if (icon != null) ...[const SizedBox(width: 8), Icon(icon, size: 20, color: Colors.white)],
                  ],
                ),
        ),
      ),
    );
  }
}

/// White square back button used on the inner sign-in screens.
class AuthBackButton extends StatelessWidget {
  const AuthBackButton({super.key});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.pop(context),
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: AuthColors.softShadow),
        child: const Icon(Icons.arrow_forward_ios_rounded, size: 18, color: AuthColors.ink),
      ),
    );
  }
}

/// Field label above an input.
class AuthLabel extends StatelessWidget {
  final String text;
  const AuthLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, right: 2),
      child: Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AuthColors.ink80)),
    );
  }
}

/// Input decoration shared by the sign-in fields: soft fill, crimson focus ring.
InputDecoration authInputDecoration({required String hint, IconData? icon, Color? fillColor}) {
  OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: color, width: width),
      );
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: AuthColors.ink40, fontSize: 15, fontWeight: FontWeight.w500),
    filled: true,
    fillColor: fillColor ?? Colors.white,
    suffixIcon: icon == null ? null : Icon(icon, color: AuthColors.crimson, size: 22),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
    border: border(Colors.transparent, 1.5),
    enabledBorder: border(Colors.transparent, 1.5),
    focusedBorder: border(AuthColors.crimson, 1.5),
    errorBorder: border(Colors.red.shade400, 1.5),
    focusedErrorBorder: border(Colors.red.shade400, 1.5),
  );
}
