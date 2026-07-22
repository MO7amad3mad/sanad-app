import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/app_colors.dart';
import '../../core/app_navigation.dart';
import '../../core/sanad_destination.dart';
import '../../services/app_route_resolver.dart';
import '../../services/profile_service.dart';
import '../auth/auth_screen.dart';
import '../chat/chat_screen.dart';
import '../widgets/sanad_pattern_background.dart';

/// شاشة الافتتاح: الشعار، الاسم الكامل؛ جلسة موجودة تنقل إلى الدردشة بلا تأخير،
/// وفي حالة عدم المصادقة يُحمَّل الشعار لا يقل عن 2.5 ثانية قبل شاشة الدخول.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _logoOpacity;
  late final Animation<double> _textOpacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _logoOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 0.55, curve: Curves.easeOut),
    );
    _textOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.35, 1, curve: Curves.easeOut),
    );
    _controller.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _scheduleNavigation();
    });
  }

  Future<void> _scheduleNavigation() async {
    final profileService = context.read<ProfileService>();
    final sw = Stopwatch()..start();
    final route = await resolveInitialDestination(
      profileService: profileService,
    );
    if (route.destination == SanadDestination.chat) {
      final p = route.preloadedProfile;
      final nick = p?.nickname?.trim();
      final user = p?.username?.trim();
      final label = (nick != null && nick.isNotEmpty)
          ? nick
          : ((user != null && user.isNotEmpty) ? user : 'ضيف/مستخدم');
      debugPrint(
        'سند: دخول تلقائي ناجح — تمت تهيئة الجلسة وتحميل الملف؛ مرحباً بعودتك ($label).',
      );
    } else {
      final remaining = const Duration(milliseconds: 2500) - sw.elapsed;
      if (remaining > Duration.zero) {
        await Future<void>.delayed(remaining);
      }
    }
    if (!mounted) return;
    final next = switch (route.destination) {
      SanadDestination.auth => const AuthScreen(),
      SanadDestination.chat =>
        ChatScreen(initialProfile: route.preloadedProfile),
    };
    await pushSanadReplacement(context, next);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SanadPatternBackground(
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FadeTransition(
                    opacity: _logoOpacity,
                    child: _LogoGlow(
                      child: Image.asset(
                        'assets/images/sanad_core_symbol.png',
                        height: 140,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  FadeTransition(
                    opacity: _textOpacity,
                    child: Column(
                      children: [
                        Text(
                          'سَنَد - رفيقك النفسي',
                          textAlign: TextAlign.center,
                          textDirection: TextDirection.rtl,
                          style: GoogleFonts.tajawal(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: SanadColors.maroon,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'SANAD',
                          style: GoogleFonts.tajawal(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: SanadColors.maroon,
                            letterSpacing: 3,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Refeeqak An-Nafsi',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.tajawal(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: SanadColors.maroon.withValues(alpha: 0.82),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LogoGlow extends StatelessWidget {
  const _LogoGlow({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 200,
          height: 200,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: SanadColors.gold.withValues(alpha: 0.55),
                blurRadius: 48,
                spreadRadius: 8,
              ),
            ],
          ),
        ),
        child,
      ],
    );
  }
}
