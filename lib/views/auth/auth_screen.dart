import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_colors.dart';
import '../../core/app_navigation.dart';
import '../profile/profile_setup_screen.dart';
import '../../providers/auth_provider.dart';
import '../../services/profile_service.dart';
import '../widgets/sanad_pattern_background.dart';
import '../widgets/sanad_primary_button.dart';

/// شاشة التسجيل/الدخول وحساب ضيف وفق الموكب الموحَّد لهوية سند.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _userController = TextEditingController();
  final _passController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isSignUp = true;

  @override
  void dispose() {
    _userController.dispose();
    _passController.dispose();
    super.dispose();
  }

  Future<void> _submit(AuthProvider auth) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final profileService = context.read<ProfileService>();
    final err = await auth.handleAuth(
      username: _userController.text,
      password: _passController.text,
      isSignUp: _isSignUp,
    );
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تحقق من تأكيد الحساب في البريد إن كان مفعّلاً عندكم.'),
        ),
      );
      return;
    }
    if (!mounted) return;
    await profileService.ensureRegisteredProfile(
      userId: uid,
      username: _userController.text.trim(),
    );
    if (!mounted) return;
    await pushSanadReplacement(context, const ProfileSetupScreen());
  }

  Future<void> _guest(AuthProvider auth) async {
    final profileService = context.read<ProfileService>();
    final err = await auth.signInGuest();
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;
    await profileService.ensureGuestProfile(uid);
    if (!mounted) return;
    await pushSanadReplacement(context, const ProfileSetupScreen());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            const Positioned.fill(
              child: SanadPatternBackground(
                color: SanadColors.beige,
                child: SizedBox.expand(),
              ),
            ),
            Column(
              children: [
                _AuthHeader(height: MediaQuery.of(context).size.height * 0.32),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
                    child: Consumer<AuthProvider>(
                      builder: (context, auth, _) {
                        return Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'سجّل لتأمين خصوصيتك',
                                textAlign: TextAlign.center,
                                textDirection: TextDirection.rtl,
                                style: GoogleFonts.tajawal(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: SanadColors.maroon,
                                ),
                              ),
                              const SizedBox(height: 18),
                              TextFormField(
                                controller: _userController,
                                textAlign: TextAlign.right,
                                textDirection: TextDirection.rtl,
                                decoration: const InputDecoration(
                                  labelText: 'اسم المستخدم',
                                  hintText: 'اختر اسمًا يمثّلك',
                                ),
                                validator: (v) {
                                  if (v == null || v.trim().length < 3) {
                                    return 'الرجاء إدخال اسم مستخدم لا يقل عن 3 حروف.';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _passController,
                                obscureText: true,
                                textAlign: TextAlign.right,
                                textDirection: TextDirection.rtl,
                                decoration: const InputDecoration(
                                  labelText: 'كلمة المرور',
                                  hintText: '••••••••',
                                ),
                                validator: (v) {
                                  if (v == null || v.length < 6) {
                                    return 'كلمة المرور يجب ألا تقل عن 6 أحرف.';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 22),
                              SanadPrimaryButton(
                                label: _isSignUp ? 'سجّل الآن' : 'تسجيل الدخول',
                                isLoading: auth.isLoading,
                                onPressed:
                                    auth.isLoading ? null : () => _submit(auth),
                                enabled: !auth.isLoading,
                              ),
                              const SizedBox(height: 14),
                              TextButton(
                                onPressed: auth.isLoading
                                    ? null
                                    : () {
                                        setState(() => _isSignUp = !_isSignUp);
                                      },
                                child: Text(
                                  _isSignUp
                                      ? 'لدي حساب — تسجيل الدخول'
                                      : 'حساب جديد — التسجيل',
                                  style: GoogleFonts.tajawal(
                                    fontSize: 14,
                                    color: SanadColors.maroon,
                                    decoration: TextDecoration.underline,
                                  ),
                                  textAlign: TextAlign.center,
                                  textDirection: TextDirection.rtl,
                                ),
                              ),
                              const SizedBox(height: 6),
                              TextButton(
                                onPressed: auth.isLoading
                                    ? null
                                    : () => _guest(auth),
                                child: Text(
                                  'أو ادخل كضيف',
                                  style: GoogleFonts.tajawal(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: SanadColors.deepGray,
                                  ),
                                  textAlign: TextAlign.center,
                                  textDirection: TextDirection.rtl,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AuthHeader extends StatelessWidget {
  const _AuthHeader({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipPath(
      clipper: _HeaderCurve(),
      child: Container(
        height: height,
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [SanadColors.maroon, Color(0xFF5C0505)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: SanadColors.gold, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: SanadColors.gold.withValues(alpha: 0.55),
                    blurRadius: 24,
                  ),
                ],
              ),
              child: ClipOval(
                child: Image.asset(
                  'assets/images/sanad_core_symbol.png',
                  height: 88,
                  width: 88,
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderCurve extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    path.lineTo(0, size.height - 28);
    path.quadraticBezierTo(
      size.width * 0.5,
      size.height,
      size.width,
      size.height - 28,
    );
    path.lineTo(size.width, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
