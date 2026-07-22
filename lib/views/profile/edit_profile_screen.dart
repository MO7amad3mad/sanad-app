import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_colors.dart';
import '../../models/gender.dart';
import '../../services/profile_service.dart';
import '../widgets/sanad_pattern_background.dart';
import '../widgets/sanad_primary_button.dart';

/// تعديل اللقب والعمر والجنس مع التحقق من الحقول.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nickname = TextEditingController();
  double _age = 25;
  Gender? _gender;
  bool _loading = true;
  bool _saving = false;

  @override
  void dispose() {
    _nickname.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    final p = await context.read<ProfileService>().fetchProfile(uid);
    if (!mounted) return;
    setState(() {
      if (p != null) {
        _nickname.text = p.nickname ?? '';
        if (p.age != null && p.age! > 0) _age = p.age!.toDouble();
        _gender = p.gender;
      }
      _loading = false;
    });
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_gender == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اختر الجنس من فضلك.')),
      );
      return;
    }
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;

    setState(() => _saving = true);
    try {
      await context.read<ProfileService>().saveDemographics(
            userId: uid,
            nickname: _nickname.text,
            age: _age.round(),
            gender: _gender!,
          );
      if (!mounted) return;
      Navigator.of(context).pop();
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
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text('تعديل الملف الشخصي', style: GoogleFonts.tajawal()),
        ),
        body: _loading
            ? const Center(
                child: CircularProgressIndicator(color: SanadColors.maroon),
              )
            : SanadPatternBackground(
                child: SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'عدّل اللقب والعمر والجنس ليتوافق سند معك.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.tajawal(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: SanadColors.maroon,
                            ),
                          ),
                          const SizedBox(height: 18),
                          TextFormField(
                            controller: _nickname,
                            textAlign: TextAlign.right,
                            textDirection: TextDirection.rtl,
                            decoration: const InputDecoration(
                              labelText: 'اللقب',
                              hintText: 'مثلاً: محمد',
                            ),
                            validator: (v) {
                              if (v == null || v.trim().length < 2) {
                                return 'اللقب يجب ألا يقل عن حرفين.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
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
                              overlayShape: const RoundSliderOverlayShape(
                                  overlayRadius: 18),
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
                          const SizedBox(height: 16),
                          Text(
                            'الجنس',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.tajawal(
                              fontWeight: FontWeight.w600,
                              color: SanadColors.maroon,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _SmallGender(
                                  label: 'أنثى',
                                  icon: Icons.woman_rounded,
                                  selected: _gender == Gender.female,
                                  onTap: () =>
                                      setState(() => _gender = Gender.female),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _SmallGender(
                                  label: 'ذكر',
                                  icon: Icons.man_rounded,
                                  selected: _gender == Gender.male,
                                  onTap: () =>
                                      setState(() => _gender = Gender.male),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 28),
                          SanadPrimaryButton(
                            label: 'حفظ التعديلات',
                            isLoading: _saving,
                            enabled: !_saving,
                            onPressed: _saving ? null : _save,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _SmallGender extends StatelessWidget {
  const _SmallGender({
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
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? SanadColors.maroon : SanadColors.gold,
              width: 2,
            ),
            color: Colors.white.withValues(alpha: 0.85),
          ),
          child: Column(
            children: [
              Icon(icon, color: SanadColors.maroon, size: 36),
              const SizedBox(height: 6),
              Text(label, style: GoogleFonts.tajawal(fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}
