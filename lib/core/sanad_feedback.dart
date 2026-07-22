import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// رسالة ودّية عند انقطاع الشبكة أو فشل واجهة Groq.
///
/// [detail] تفاصيل تقنية اختيارية (رسالة الاستثناء، كود الخطأ، إلخ).
void showSanadNetworkSnackBar(BuildContext context, {String? detail}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.clearSnackBars();
  final trimmed = detail?.trim();
  messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      duration: trimmed != null && trimmed.isNotEmpty
          ? const Duration(seconds: 10)
          : const Duration(seconds: 5),
      backgroundColor: SanadColors.maroon.withValues(alpha: 0.95),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: SanadColors.gold, width: 1.2),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'يا غالي، يبدو في مشكلة في الشبكة، أنا جنبك بس نتأكد من الاتصال ونواصل.',
            textDirection: TextDirection.rtl,
            style: GoogleFonts.tajawal(
              color: SanadColors.gold,
              height: 1.35,
            ),
          ),
          if (trimmed != null && trimmed.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              trimmed,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.left,
              style: GoogleFonts.tajawal(
                color: SanadColors.gold.withValues(alpha: 0.88),
                fontSize: 12.5,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    ),
  );
}
