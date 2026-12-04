import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../l10n/l10n_helpers.dart';
import '../theme/forge_theme.dart';

/// Prominent high-contrast GitHub Sign-In button backed by Firebase Auth.
class GitHubSignInButton extends StatefulWidget {
  const GitHubSignInButton({
    super.key,
    required this.onPressed,
    this.isLoading = false,
  });

  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  State<GitHubSignInButton> createState() => _GitHubSignInButtonState();
}

class _GitHubSignInButtonState extends State<GitHubSignInButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null && !widget.isLoading;

    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _isPressed = true) : null,
      onTapUp: enabled ? (_) => setState(() => _isPressed = false) : null,
      onTapCancel: enabled ? () => setState(() => _isPressed = false) : null,
      child: AnimatedScale(
        scale: _isPressed ? 0.985 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: SizedBox(
          width: double.infinity,
          height: 54,
          child: FilledButton(
            onPressed: enabled
                ? () {
                    HapticFeedback.lightImpact();
                    widget.onPressed?.call();
                  }
                : null,
            style: FilledButton.styleFrom(
              backgroundColor: ForgeColors.buttonPrimaryBg,
              disabledBackgroundColor: const Color(0xD9F4F6F9),
              foregroundColor: ForgeColors.buttonPrimaryFg,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 24),
            ),
            child: widget.isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: ForgeColors.buttonPrimaryFg,
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const RepaintBoundary(
                        child: _GitHubMark(size: 20),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        context.l10n.continueWithGithub,
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _GitHubMark extends StatelessWidget {
  const _GitHubMark({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _GitHubMarkPainter(),
    );
  }
}

class _GitHubMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;
    canvas.save();
    canvas.scale(scale, scale);

    final paint = Paint()
      ..color = ForgeColors.buttonPrimaryFg
      ..style = PaintingStyle.fill;

    final path = Path()
      ..moveTo(12.0, 1.27)
      ..arcToPoint(
        const Offset(8.52, 22.73),
        radius: const Radius.circular(11.0),
        largeArc: false,
        clockwise: false,
      )
      ..cubicTo(9.07, 22.82, 9.25, 22.49, 9.25, 22.20)
      ..lineTo(9.25, 20.35)
      ..cubicTo(6.22, 21.01, 5.58, 18.90, 5.58, 18.90)
      ..cubicTo(5.08, 17.64, 4.37, 17.30, 4.37, 17.30)
      ..cubicTo(3.38, 16.62, 4.44, 16.64, 4.44, 16.64)
      ..cubicTo(5.53, 16.72, 6.11, 17.76, 6.11, 17.76)
      ..cubicTo(7.08, 19.42, 8.65, 18.94, 9.27, 18.66)
      ..cubicTo(9.37, 17.96, 9.65, 17.48, 9.96, 17.21)
      ..cubicTo(7.54, 16.94, 5.00, 16.00, 5.00, 11.83)
      ..cubicTo(5.00, 10.64, 5.42, 9.67, 6.12, 8.91)
      ..cubicTo(6.01, 8.63, 5.63, 7.52, 6.23, 6.02)
      ..cubicTo(6.23, 6.02, 7.15, 5.73, 9.23, 7.14)
      ..arcToPoint(
        const Offset(14.69, 7.14),
        radius: const Radius.circular(10.4),
        largeArc: false,
        clockwise: true,
      )
      ..cubicTo(16.77, 5.73, 17.69, 6.02, 17.69, 6.02)
      ..cubicTo(18.29, 7.52, 17.91, 8.63, 17.80, 8.91)
      ..cubicTo(18.50, 9.67, 18.92, 10.64, 18.92, 11.83)
      ..cubicTo(18.92, 16.01, 16.37, 16.93, 13.94, 17.20)
      ..cubicTo(14.33, 17.54, 14.68, 18.21, 14.68, 19.24)
      ..lineTo(14.68, 22.26)
      ..cubicTo(14.68, 22.55, 14.86, 22.89, 15.42, 22.78)
      ..arcToPoint(
        const Offset(12.0, 1.27),
        radius: const Radius.circular(11.0),
        largeArc: false,
        clockwise: false,
      )
      ..close();

    canvas.drawPath(path, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
