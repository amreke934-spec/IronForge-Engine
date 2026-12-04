import 'package:flutter/material.dart';
import '../theme/forge_theme.dart';

/// Precision geometric emblem for Forge Command.
class ForgeLogo extends StatelessWidget {
  const ForgeLogo({
    super.key,
    this.size = 76,
  });

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: ForgeColors.surface,
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(
          color: ForgeColors.borderStrong,
          width: 1,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x55000000),
            blurRadius: 24,
            offset: Offset(0, 12),
          ),
          BoxShadow(
            color: ForgeColors.accentSoft,
            blurRadius: 32,
            spreadRadius: -8,
          ),
        ],
      ),
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _ForgeMarkPainter(),
        ),
      ),
    );
  }
}

class _ForgeMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final steelPaint = Paint()
      ..color = ForgeColors.textPrimary
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.065
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final accentPaint = Paint()
      ..color = ForgeColors.accent
      ..style = PaintingStyle.fill;

    // Outer architectural hexagon frame
    final hex = Path()
      ..moveTo(w * 0.50, h * 0.20)
      ..lineTo(w * 0.76, h * 0.35)
      ..lineTo(w * 0.76, h * 0.65)
      ..lineTo(w * 0.50, h * 0.80)
      ..lineTo(w * 0.24, h * 0.65)
      ..lineTo(w * 0.24, h * 0.35)
      ..close();

    canvas.drawPath(hex, steelPaint);

    // Command chevron inside the forged frame
    final chevron = Path()
      ..moveTo(w * 0.38, h * 0.42)
      ..lineTo(w * 0.48, h * 0.50)
      ..lineTo(w * 0.38, h * 0.58);

    canvas.drawPath(chevron, steelPaint);

    // Forged terminal strike bar in warm copper-amber
    final barRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.52, h * 0.54, w * 0.14, h * 0.055),
      Radius.circular(w * 0.03),
    );
    canvas.drawRRect(barRect, accentPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
