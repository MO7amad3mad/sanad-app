import 'package:flutter/material.dart';

/// استبدال الجذر بانتقال ناعِم بعد الشاشات الكبيرة.
Future<void> pushSanadReplacement(
  BuildContext context,
  Widget page, {
  Duration duration = const Duration(milliseconds: 380),
}) {
  return Navigator.of(context).pushReplacement(
    PageRouteBuilder<void>(
      transitionDuration: duration,
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, animation, __, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: child,
        );
      },
    ),
  );
}
