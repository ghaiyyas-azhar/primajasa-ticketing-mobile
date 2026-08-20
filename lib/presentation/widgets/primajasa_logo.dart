import 'package:flutter/material.dart';

import '../../core/theme.dart';

/// Primajasa brand logo widget.
///
/// Displays the stylized "P" monogram inside a rounded square,
/// with the wordmark below when [showWordmark] is true.
class PrimajasaLogo extends StatelessWidget {
  const PrimajasaLogo({
    super.key,
    this.size = 72,
    this.showWordmark = false,
    this.wordmarkColor = Colors.white,
  });

  final double size;

  final bool showWordmark;

  final Color wordmarkColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _PrimajasaLogoPainter(),
          ),
        ),
        if (showWordmark) ...[
          SizedBox(height: size * 0.16),
          Text(
            'PRIMAJASA',
            style: TextStyle(
              color: wordmarkColor,
              fontSize: size * 0.28,
              fontWeight: FontWeight.w800,
              letterSpacing: size * 0.04,
            ),
          ),
        ],
      ],
    );
  }
}

/// Paints the Primajasa logo: rounded white square with a stylized "P"
/// and a horizontal bus silhouette beneath it.
class _PrimajasaLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width * 0.22;

    // White rounded-square background with subtle shadow
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.12)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, size.height * 0.03, size.width, size.height * 0.94),
        Radius.circular(r),
      ),
      shadowPaint,
    );

    final bgPaint = Paint()..color = Colors.white;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, size.height * 0.03, size.width, size.height * 0.94),
        Radius.circular(r),
      ),
      bgPaint,
    );

    // Draw the stylized "P" letter
    final brandPaint = Paint()
      ..color = AppTheme.primary
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final top = size.height * 0.20;
    final bot = size.height * 0.74;
    final left = size.width * 0.30;
    final pWidth = size.width * 0.36;
    final strokeW = size.width * 0.08;

    brandPaint.strokeWidth = strokeW;

    // Vertical stroke of P
    final path = Path()
      ..moveTo(left, top)
      ..lineTo(left, bot);
    canvas.drawPath(path, brandPaint);

    // Bowl of P (arc at top-right)
    final bowlPaint = Paint()
      ..color = AppTheme.primary
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = strokeW;

    final bowlPath = Path()
      ..moveTo(left, top)
      ..quadraticBezierTo(
        left + pWidth * 1.2,
        top,
        left + pWidth * 1.2,
        top + (bot - top) * 0.45,
      )
      ..quadraticBezierTo(
        left + pWidth * 1.2,
        top + (bot - top) * 0.82,
        left,
        top + (bot - top) * 0.82,
      );
    canvas.drawPath(bowlPath, bowlPaint);

    // Small filled accent dot (bus headlight motif)
    final dotPaint = Paint()..color = AppTheme.secondary;
    canvas.drawCircle(
      Offset(left + pWidth * 0.95, top + (bot - top) * 0.82),
      strokeW * 0.45,
      dotPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
