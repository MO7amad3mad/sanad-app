import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/app_colors.dart';

/// خلفية بيج مع نجوم/زخارف خفيفة تشبه النسيج السوداني دون إثقال بصري.
class SanadPatternBackground extends StatelessWidget {
  const SanadPatternBackground({
    super.key,
    required this.child,
    this.color = SanadColors.patternWarm,
  });

  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: color),
        CustomPaint(
          painter: _StarTilePainter(),
          child: const SizedBox.expand(),
        ),
        child,
      ],
    );
  }
}

class _StarTilePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = SanadColors.gold.withValues(alpha: 0.07)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;

    const step = 56.0;
    for (double y = 0; y < size.height + step; y += step) {
      for (double x = 0; x < size.width + step; x += step) {
        _drawStar(canvas, Offset(x, y), 7, paint);
      }
    }

    final arch = Path()
      ..moveTo(size.width * 0.18, 0)
      ..quadraticBezierTo(
        size.width * 0.5,
        size.height * 0.22,
        size.width * 0.82,
        0,
      )
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height * 0.38)
      ..quadraticBezierTo(
        size.width * 0.5,
        size.height * 0.25,
        0,
        size.height * 0.38,
      )
      ..lineTo(0, 0)
      ..close();

    canvas.drawPath(
      arch,
      Paint()
        ..color = SanadColors.maroon.withValues(alpha: 0.05)
        ..style = PaintingStyle.fill,
    );
  }

  void _drawStar(Canvas canvas, Offset c, double r, Paint paint) {
    const points = 8;
    final path = Path();
    for (var i = 0; i < points * 2; i++) {
      final angle = (math.pi / points) * i - math.pi / 2;
      final radius = i.isEven ? r : r * 0.45;
      final x = c.dx + radius * math.cos(angle);
      final y = c.dy + radius * math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
