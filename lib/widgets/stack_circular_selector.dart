import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/repository_item.dart';
import '../theme/forge_theme.dart';

/// Two prominent side-by-side circular radio cards for selecting Flutter or Kotlin.
class StackCircularSelector extends StatelessWidget {
  const StackCircularSelector({
    super.key,
    required this.selectedStack,
    required this.onChanged,
  });

  final TechStack selectedStack;
  final ValueChanged<TechStack> onChanged;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _CircularStackCard(
            stack: TechStack.flutter,
            isSelected: selectedStack == TechStack.flutter,
            activeColor: const Color(0xFF38BDF8),
            activeBackground: const Color(0xFF141C27),
            onTap: () {
              if (selectedStack != TechStack.flutter) {
                HapticFeedback.selectionClick();
                onChanged(TechStack.flutter);
              }
            },
            icon: const _FlutterEmblem(size: 50),
          ),
          const SizedBox(width: 20),
          _CircularStackCard(
            stack: TechStack.kotlin,
            isSelected: selectedStack == TechStack.kotlin,
            activeColor: const Color(0xFF3DDC84),
            activeBackground: const Color(0xFF121E19),
            onTap: () {
              if (selectedStack != TechStack.kotlin) {
                HapticFeedback.selectionClick();
                onChanged(TechStack.kotlin);
              }
            },
            icon: const _AndroidRobotEmblem(size: 50),
          ),
        ],
      ),
    );
  }
}

class _CircularStackCard extends StatelessWidget {
  const _CircularStackCard({
    required this.stack,
    required this.isSelected,
    required this.activeColor,
    required this.activeBackground,
    required this.onTap,
    required this.icon,
  });

  final TechStack stack;
  final bool isSelected;
  final Color activeColor;
  final Color activeBackground;
  final VoidCallback onTap;
  final Widget icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      label: stack.label,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 180),
          opacity: isSelected ? 1.0 : 0.58,
          child: AnimatedScale(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            scale: isSelected ? 1.0 : 0.96,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              width: 142,
              height: 142,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected ? activeBackground : const Color(0xFF10141C),
                border: Border.all(
                  color: isSelected ? activeColor : ForgeColors.border,
                  width: isSelected ? 2.0 : 1.0,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: activeColor.withAlpha(72),
                          blurRadius: 26,
                          spreadRadius: -4,
                        ),
                      ]
                    : null,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  icon,
                  const SizedBox(height: 10),
                  Text(
                    stack.label,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                      letterSpacing: -0.2,
                      color: isSelected
                          ? ForgeColors.textPrimary
                          : ForgeColors.textSecondary,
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

class _FlutterEmblem extends StatelessWidget {
  const _FlutterEmblem({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.square(size),
        painter: _FlutterLogoPainter(),
      ),
    );
  }
}

class _FlutterLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    canvas.save();
    canvas.scale(s, s);

    final lightBlue = Paint()..color = const Color(0xFF54C5F8);
    final whiteHighlight = Paint()..color = const Color(0xFFE6F7FF);
    final midBlue = Paint()..color = const Color(0xFF29B6F6);
    final deepBlue = Paint()..color = const Color(0xFF01579B);

    // Upper diagonal beam
    final upperBeam = Path()
      ..moveTo(14.31, 2.0)
      ..lineTo(4.0, 12.31)
      ..lineTo(7.19, 15.5)
      ..lineTo(20.69, 2.0)
      ..close();
    canvas.drawPath(upperBeam, lightBlue);

    // Subtle crisp inner highlight along top edge
    final highlightEdge = Path()
      ..moveTo(14.31, 2.0)
      ..lineTo(15.4, 2.0)
      ..lineTo(5.1, 12.31)
      ..lineTo(4.0, 12.31)
      ..close();
    canvas.drawPath(highlightEdge, whiteHighlight);

    // Lower chevron upper wing
    final lowerWing = Path()
      ..moveTo(14.31, 11.55)
      ..lineTo(8.79, 17.08)
      ..lineTo(11.98, 20.27)
      ..lineTo(20.69, 11.55)
      ..close();
    canvas.drawPath(lowerWing, lightBlue);

    // Lower junction mid-blue diamond
    final diamond = Path()
      ..moveTo(11.98, 20.27)
      ..lineTo(14.31, 22.6)
      ..lineTo(20.69, 22.6)
      ..lineTo(15.17, 17.08)
      ..close();
    canvas.drawPath(diamond, midBlue);

    // Deep blue shadow triangle
    final shadowTriangle = Path()
      ..moveTo(8.79, 17.08)
      ..lineTo(11.98, 20.27)
      ..lineTo(15.17, 17.08)
      ..lineTo(11.98, 13.89)
      ..close();
    canvas.drawPath(shadowTriangle, deepBlue);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _AndroidRobotEmblem extends StatelessWidget {
  const _AndroidRobotEmblem({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.square(size),
        painter: _AndroidRobotPainter(),
      ),
    );
  }
}

class _AndroidRobotPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    canvas.save();
    canvas.scale(s, s);

    final greenPaint = Paint()
      ..color = const Color(0xFF3DDC84)
      ..style = PaintingStyle.fill;

    final antennaPaint = Paint()
      ..color = const Color(0xFF3DDC84)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;

    final eyePaint = Paint()
      ..color = const Color(0xFF121E19)
      ..style = PaintingStyle.fill;

    // Antennae
    canvas.drawLine(const Offset(7.2, 4.6), const Offset(8.9, 7.6), antennaPaint);
    canvas.drawLine(const Offset(16.8, 4.6), const Offset(15.1, 7.6), antennaPaint);

    // Android robot head dome
    final headRect = const Rect.fromLTWH(4.0, 7.2, 16.0, 14.0);
    final headPath = Path()
      ..addArc(headRect, 3.14159265, 3.14159265)
      ..lineTo(20.0, 15.2)
      ..lineTo(4.0, 15.2)
      ..close();
    canvas.drawPath(headPath, greenPaint);

    // Eyes
    canvas.drawCircle(const Offset(8.7, 11.7), 1.05, eyePaint);
    canvas.drawCircle(const Offset(15.3, 11.7), 1.05, eyePaint);

    // Subtle body pill shoulders below head to match iconic Android robot silhouette
    final body = RRect.fromRectAndCorners(
      const Rect.fromLTWH(4.0, 16.3, 16.0, 4.5),
      bottomLeft: const Radius.circular(2.4),
      bottomRight: const Radius.circular(2.4),
      topLeft: const Radius.circular(0.8),
      topRight: const Radius.circular(0.8),
    );
    canvas.drawRRect(body, greenPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
