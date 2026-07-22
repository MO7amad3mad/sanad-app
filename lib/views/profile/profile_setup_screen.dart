import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_colors.dart';
import '../../core/app_navigation.dart';
import '../../models/gender.dart';
import '../../services/profile_service.dart';
import '../chat/chat_screen.dart';
import '../widgets/sanad_pattern_background.dart';
import '../widgets/sanad_primary_button.dart';

/// جمع اللقب والعمر والجنس وفق الموكّب الموحَّد لتخصيص خطاب الذكاء.
class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nickname = TextEditingController();
  double _age = 25;
  Gender? _gender;
  bool _saving = false;

  @override
  void dispose() {
    _nickname.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;
    if (_gender == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اختر الجنس من فضلك.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final profileService = context.read<ProfileService>();
      await profileService.saveDemographics(
        userId: uid,
        nickname: _nickname.text,
        age: _age.round(),
        gender: _gender!,
      );
      if (!mounted) return;
      await pushSanadReplacement(context, const ChatScreen());
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SanadPatternBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'تعرّف علينا لنخدمك أفضل',
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: GoogleFonts.tajawal(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: SanadColors.maroon,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'اللقب (مثلاً: محمد)',
                    textAlign: TextAlign.right,
                    textDirection: TextDirection.rtl,
                    style: GoogleFonts.tajawal(color: SanadColors.maroon),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _nickname,
                    textAlign: TextAlign.right,
                    textDirection: TextDirection.rtl,
                    decoration: const InputDecoration(
                      hintText: 'اللقب (مثلاً: محمد)',
                    ),
                    validator: (v) {
                      if (v == null || v.trim().length < 2) {
                        return 'اللقب يجب ألا يقل عن حرفين.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'العمر',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.tajawal(
                      fontWeight: FontWeight.w600,
                      color: SanadColors.maroon,
                    ),
                  ),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 14,
                        elevation: 2,
                      ),
                      overlayShape:
                          const RoundSliderOverlayShape(overlayRadius: 18),
                      activeTrackColor:
                          SanadColors.maroon.withValues(alpha: 0.6),
                      inactiveTrackColor:
                          SanadColors.gold.withValues(alpha: 0.25),
                      thumbColor: SanadColors.gold,
                    ),
                    child: Slider(
                      min: 10,
                      max: 85,
                      divisions: 75,
                      value: _age,
                      label: '${_age.round()}',
                      onChanged: (v) => setState(() => _age = v),
                    ),
                  ),
                  Text(
                    '${_age.round()} سنة',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.tajawal(color: SanadColors.deepGray),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'الجنس (ذكر/أنثى)',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.tajawal(
                      fontWeight: FontWeight.w600,
                      color: SanadColors.maroon,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _GenderCard(
                          label: 'أنثى',
                          icon: Icons.woman_rounded,
                          selected: _gender == Gender.female,
                          onTap: () => setState(() => _gender = Gender.female),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _GenderCard(
                          label: 'ذكر',
                          icon: Icons.man_rounded,
                          selected: _gender == Gender.male,
                          onTap: () => setState(() => _gender = Gender.male),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  SanadPrimaryButton(
                    label: 'استمرار',
                    isLoading: _saving,
                    enabled: !_saving,
                    onPressed: _saving ? null : _continue,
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

class _GenderCard extends StatelessWidget {
  const _GenderCard({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final border = Border.all(
        color: selected ? SanadColors.maroon : SanadColors.gold, width: 2);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0.9),
            SanadColors.gold.withValues(alpha: 0.08),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: border,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Column(
              children: [
                Icon(icon, color: SanadColors.maroon, size: 40),
                const SizedBox(height: 10),
                Text(
                  label,
                  style: GoogleFonts.tajawal(
                    fontWeight: FontWeight.w700,
                    color: SanadColors.maroon,
                  ),
                  textDirection: TextDirection.rtl,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
