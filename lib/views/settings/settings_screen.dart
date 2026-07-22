import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_colors.dart';
import '../../core/app_navigation.dart';
import '../../models/sanad_profile.dart';
import '../../providers/auth_provider.dart';
import '../../services/account_deletion_service.dart';
import '../../services/profile_service.dart';
import '../auth/auth_screen.dart';
import '../profile/edit_profile_screen.dart';

/// إعدادات سند بلُطف الموكب ومع نقاش لغوي قابل للامتداد لاحقاً.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _deleting = false;
  SanadProfile? _profile;
  bool _loadingProfile = true;

  static const String _playStoreUrl =
      'https://play.google.com/store/apps/details?id=com.next249.sanad_app';

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    SanadProfile? p;
    if (uid != null) {
      p = await context.read<ProfileService>().fetchProfile(uid);
    }
    if (!mounted) return;
    setState(() {
      _profile = p;
      _loadingProfile = false;
    });
  }

  Future<void> _confirmDelete() async {
    final go = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            backgroundColor: SanadColors.beige,
            title: Text(
              'مسح الحساب؟',
              style: GoogleFonts.tajawal(
                  fontWeight: FontWeight.w700, color: SanadColors.maroon),
            ),
            content: Text(
              'سيتم مسح كافة محادثاتك مع سند نهائياً. هل أنت متأكد؟\n\n'
              'سيُمسح أيضاً ملفّك ومفتاح anon من الجهاز عند تأكيدك. '
              'لحذف صف المصادقة نهائياً في الخلفية تحتاج دالة Edge مع مفتاح خدمة '
              '(انظر المتغير DELETE_ACCOUNT_EDGE_FN).',
              style:
                  GoogleFonts.tajawal(height: 1.45, color: SanadColors.deepGray),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child:
                    Text('إلغاء', style: GoogleFonts.tajawal(color: SanadColors.deepGray)),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.red.shade800,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text('تأكيد الحذف', style: GoogleFonts.tajawal()),
              ),
            ],
          ),
        );
      },
    );
    if (go != true || !mounted) return;

    setState(() => _deleting = true);
    try {
      await context.read<AccountDeletionService>().deleteAccountAndSignOut();
      if (!mounted) return;
      await pushSanadReplacement(context, const AuthScreen());
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  Future<void> _openEditProfile() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const EditProfileScreen()),
    );
    if (mounted) await _loadProfile();
  }

  Future<void> _shareApp() async {
    await SharePlus.instance.share(
      ShareParams(
        text: 'جرب تطبيق سند — رفيقك النفسي\n$_playStoreUrl',
        subject: 'تطبيق سند',
      ),
    );
  }

  Future<void> _showLinkGuestDialog() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const _LinkGuestAccountDialog(),
    );
    if (mounted) await _loadProfile();
  }

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    final isGuest = _profile?.guestStatus == true;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: Text('الإعدادات', style: GoogleFonts.tajawal())),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            Text(
              'اللغة',
              style: GoogleFonts.tajawal(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: SanadColors.maroon,
              ),
            ),
            const SizedBox(height: 10),
            ListTile(
              tileColor: Colors.white.withValues(alpha: 0.75),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              leading:
                  const Icon(Icons.language_rounded, color: SanadColors.maroon),
              title:
                  Text('العربية (افتراضي)', style: GoogleFonts.tajawal()),
              subtitle: Text(
                'سند مهيّأ للعربية رسمياً الآن؛ دعامات أخرى تُفعَّل مستقبلاً عبر arb.',
                style:
                    GoogleFonts.tajawal(fontSize: 12, color: SanadColors.deepGray),
              ),
              trailing: const Icon(Icons.check_circle, color: SanadColors.gold),
            ),
            const Divider(height: 32),
            Text(
              'الحساب',
              style: GoogleFonts.tajawal(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: SanadColors.maroon,
              ),
            ),
            const SizedBox(height: 10),
            if (_loadingProfile)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child:
                      CircularProgressIndicator(color: SanadColors.maroon),
                ),
              )
            else ...[
              ListTile(
                tileColor: Colors.white.withValues(alpha: 0.75),
                shape:
                    RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading:
                    const Icon(Icons.person_outline_rounded, color: SanadColors.maroon),
                title: Text('تعديل الملف الشخصي',
                    style: GoogleFonts.tajawal(fontWeight: FontWeight.w600)),
                subtitle: Text(
                  'اللقب والعمر والجنس',
                  style: GoogleFonts.tajawal(fontSize: 13, color: SanadColors.deepGray),
                ),
                trailing: const Icon(Icons.chevron_left, color: SanadColors.gold),
                onTap: _openEditProfile,
              ),
              const SizedBox(height: 10),
              ListTile(
                tileColor: Colors.white.withValues(alpha: 0.75),
                shape:
                    RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading:
                    const Icon(Icons.share_rounded, color: SanadColors.maroon),
                title: Text('مشاركة التطبيق',
                    style: GoogleFonts.tajawal(fontWeight: FontWeight.w600)),
                subtitle: Text(
                  'أرسل رابط سند لأحبّائك',
                  style: GoogleFonts.tajawal(fontSize: 13, color: SanadColors.deepGray),
                ),
                onTap: _shareApp,
              ),
              if (isGuest) ...[
                const SizedBox(height: 10),
                ListTile(
                  tileColor: SanadColors.gold.withValues(alpha: 0.25),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: SanadColors.gold, width: 1.2),
                  ),
                  leading: const Icon(Icons.link_rounded, color: SanadColors.maroon),
                  title: Text(
                    'حفظ الحساب',
                    style: GoogleFonts.tajawal(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    'اربط تقدّمك بحساب دائم (اسم مستخدم وكلمة مرور)',
                    style:
                        GoogleFonts.tajawal(fontSize: 13, color: SanadColors.deepGray),
                  ),
                  trailing:
                      const Icon(Icons.chevron_left, color: SanadColors.maroon),
                  onTap: _showLinkGuestDialog,
                ),
              ],
            ],
            const Divider(height: 32),
            Text(
              'عن التطبيق',
              style: GoogleFonts.tajawal(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: SanadColors.maroon,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'سند رفيق نفسي بروح سودانية دافئة. '
              'مشروعكم يحافظ الخصوصية ويقرّب الشعور بحكمة ومودة وبذكر لطيف، '
              'ما نقدّم تشخيصاً طبيّاً ولا نستبدِل المتخصّص لو احتاجت.',
              style: GoogleFonts.tajawal(height: 1.45, color: SanadColors.deepGray),
            ),
            if (user?.id != null) ...[
              const Divider(height: 32),
              Text(
                'معرّف جلسة مختصر',
                style: GoogleFonts.tajawal(color: SanadColors.maroon),
              ),
              const SizedBox(height: 8),
              SelectableText(
                '${user!.id.substring(0, math.min(user.id.length, 8))}···',
                style: GoogleFonts.robotoMono(fontSize: 11, color: SanadColors.deepGray),
              ),
            ],
            const Divider(height: 32),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade900,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _deleting ? null : _confirmDelete,
              child: _deleting
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      'مسح الحساب',
                      style: GoogleFonts.tajawal(fontWeight: FontWeight.w700),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LinkGuestAccountDialog extends StatefulWidget {
  const _LinkGuestAccountDialog();

  @override
  State<_LinkGuestAccountDialog> createState() => _LinkGuestAccountDialogState();
}

class _LinkGuestAccountDialogState extends State<_LinkGuestAccountDialog> {
  final _formKey = GlobalKey<FormState>();
  final _user = TextEditingController();
  final _pass = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;

    setState(() => _busy = true);
    final auth = context.read<AuthProvider>();
    final profile = context.read<ProfileService>();
    final err = await auth.linkGuestAccount(
      username: _user.text.trim(),
      password: _pass.text,
    );
    if (!mounted) return;
    if (err != null) {
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err)),
      );
      return;
    }
    try {
      await profile.markGuestUpgraded(
        userId: uid,
        username: _user.text.trim(),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('تم حفظ حسابك. يمكنك تسجيل الدخول لاحقاً بنفس البيانات.',
            style: GoogleFonts.tajawal()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        backgroundColor: SanadColors.beige,
        title: Text(
          'حفظ الحساب',
          style: GoogleFonts.tajawal(
            fontWeight: FontWeight.w700,
            color: SanadColors.maroon,
          ),
        ),
        content: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'اختر اسم مستخدم وكلمة مرور لتحفظ محادثاتك وتدخل من أي جهاز.',
                  style: GoogleFonts.tajawal(height: 1.4, color: SanadColors.deepGray),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _user,
                  textAlign: TextAlign.right,
                  decoration: const InputDecoration(labelText: 'اسم المستخدم'),
                  validator: (v) {
                    if (v == null || v.trim().length < 3) {
                      return 'ثلاثة أحرف على الأقل.';
                    }
                    if (RegExp(r'\s').hasMatch(v)) {
                      return 'بدون مسافات.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _pass,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'كلمة المرور'),
                  validator: (v) {
                    if (v == null || v.length < 6) {
                      return 'ستة أحرف على الأقل.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _confirm,
                  obscureText: true,
                  decoration:
                      const InputDecoration(labelText: 'تأكيد كلمة المرور'),
                  validator: (v) {
                    if (v != _pass.text) return 'كلمة المرور غير متطابقة.';
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: Text('إلغاء', style: GoogleFonts.tajawal(color: SanadColors.deepGray)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: SanadColors.maroon,
              foregroundColor: Colors.white,
            ),
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.2),
                  )
                : Text('ربط وحفظ', style: GoogleFonts.tajawal()),
          ),
        ],
      ),
    );
  }
}
