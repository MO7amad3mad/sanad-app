import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/app_colors.dart';

/// زرّ رئيسي ب-gradient عنابي مع دعم حالة التحميل لمنع التكرار أثناء الشبكة.
class SanadPrimaryButton extends StatelessWidget {
  const SanadPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.enabled = true,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool enabled;
  /// عندما تكون `true` يُعرض مؤشر ويُوقَف اللمس إلى أن تنتهي العملية.
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final busy = isLoading;
    final canTap = enabled && !busy && onPressed != null;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          colors: [SanadColors.maroon, Color(0xFF5C0000)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: SanadColors.maroon.withValues(alpha: 0.28),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: canTap ? onPressed : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
            child: Center(
              child: busy
                  ? const SizedBox(
                      height: 24,
                      width: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.6,
                        color: SanadColors.gold,
                      ),
                    )
                  : Text(
                      label,
                      style: GoogleFonts.tajawal(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: SanadColors.gold,
                        letterSpacing: 0.2,
                      ),
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.rtl,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
