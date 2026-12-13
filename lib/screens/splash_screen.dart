import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../utils/auth_theme.dart';
import '../services/storage_service.dart';
import 'login_screen.dart';
import 'home_screen.dart';
import 'salesman_dashboard_screen.dart';
import 'manstock_dashboard_screen.dart';
import 'admin_dashboard_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _checkSessionAndNavigate();
  }

  Future<void> _checkSessionAndNavigate() async {
    await Future.delayed(const Duration(seconds: 3));
    if (!mounted) return;

    // Check if user is already logged in
    final storage = StorageService();
    final token = await storage.getToken();
    final userType = await storage.getUserType();

    Widget nextScreen;
    if (token != null && token.isNotEmpty) {
      // User is logged in, route based on type
      if (userType == 'ADMIN') {
        nextScreen = const AdminDashboardScreen();
      } else if (userType == 'SALESMAN') {
        nextScreen = const SalesmanDashboardScreen();
      } else if (userType == 'MANSTOCK') {
        nextScreen = const ManstockDashboardScreen();
      } else {
        nextScreen = const HomeScreen();
      }
    } else {
      // User is not logged in, go to login
      nextScreen = const LoginScreen();
    }

    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => nextScreen,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          const begin = Offset(1.0, 0.0);
          const end = Offset.zero;
          const curve = Curves.easeInOutCubic;
          var tween = Tween(
            begin: begin,
            end: end,
          ).chain(CurveTween(curve: curve));
          return SlideTransition(
            position: animation.drive(tween),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 800),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(gradient: AuthColors.header),
        child: SafeArea(
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Faint rings behind the logo
              const Positioned(top: 40, child: AuthRings(size: 420)),

              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const AuthLogoTile(size: 132)
                      .animate()
                      .scale(duration: 700.ms, curve: Curves.easeOutBack, begin: const Offset(0.8, 0.8)),
                  const SizedBox(height: 32),
                  const Text(
                    kBrandName,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: 0.5),
                  ).animate().fadeIn(delay: 300.ms, duration: 600.ms).slideY(begin: 0.2, end: 0),
                  const SizedBox(height: 14),
                  const AuthGoldLine().animate().fadeIn(delay: 500.ms, duration: 600.ms),
                  const SizedBox(height: 14),
                  Text(
                    'قطع غيار أصلية · موثوقة',
                    style: TextStyle(fontSize: 14, color: Colors.white.withOpacity(0.78)),
                  ).animate().fadeIn(delay: 600.ms, duration: 600.ms),
                ],
              ),

              // Loading dots + version
              Positioned(
                bottom: 28,
                left: 0,
                right: 0,
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _dot(22, AuthColors.gold),
                        const SizedBox(width: 6),
                        _dot(6, Colors.white.withOpacity(0.35)),
                        const SizedBox(width: 6),
                        _dot(6, Colors.white.withOpacity(0.35)),
                      ],
                    ).animate(onPlay: (c) => c.repeat(reverse: true)).fadeIn(duration: 700.ms),
                    const SizedBox(height: 14),
                    FutureBuilder<PackageInfo>(
                      future: PackageInfo.fromPlatform(),
                      builder: (context, snap) => Text(
                        snap.hasData ? 'الإصدار ${snap.data!.version}' : '',
                        style: TextStyle(fontSize: 11, color: Colors.white.withOpacity(0.5)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dot(double width, Color color) => Container(
        width: width,
        height: 6,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
      );
}