import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Geometric Chess DNA brand mark: a tournament rook crest interwoven with a
/// restrained brass double-helix motif.
class ChessDnaBrandMark extends StatelessWidget {
  const ChessDnaBrandMark({
    super.key,
    this.size = 44,
    this.backgroundColor = const Color(0xFF1B4332),
    this.pieceColor = const Color(0xFFF6F3EC),
    this.accentColor = const Color(0xFFD4A44C),
    this.showContainer = true,
  });

  final double size;
  final Color backgroundColor;
  final Color pieceColor;
  final Color accentColor;
  final bool showContainer;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _BrandMarkPainter(
          backgroundColor: backgroundColor,
          pieceColor: pieceColor,
          accentColor: accentColor,
          showContainer: showContainer,
        ),
      ),
    );
  }
}

class _BrandMarkPainter extends CustomPainter {
  const _BrandMarkPainter({
    required this.backgroundColor,
    required this.pieceColor,
    required this.accentColor,
    required this.showContainer,
  });

  final Color backgroundColor;
  final Color pieceColor;
  final Color accentColor;
  final bool showContainer;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    if (showContainer) {
      final rrect = RRect.fromRectAndRadius(
        Offset.zero & size,
        Radius.circular(w * 0.24),
      );
      canvas.drawRRect(rrect, Paint()..color = backgroundColor);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.06, h * 0.06, w * 0.88, h * 0.88),
          Radius.circular(w * 0.19),
        ),
        Paint()
          ..color = accentColor.withValues(alpha: 0.36)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1, w * 0.022),
      );
    }

    final rookPaint = Paint()..color = pieceColor;
    final base1 = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.24, h * 0.72, w * 0.52, h * 0.10),
      Radius.circular(w * 0.025),
    );
    final base2 = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.30, h * 0.65, w * 0.40, h * 0.08),
      Radius.circular(w * 0.015),
    );
    final tower = Path()
      ..moveTo(w * 0.355, h * 0.36)
      ..lineTo(w * 0.645, h * 0.36)
      ..lineTo(w * 0.675, h * 0.66)
      ..lineTo(w * 0.325, h * 0.66)
      ..close();
    final collar = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.29, h * 0.30, w * 0.42, h * 0.08),
      Radius.circular(w * 0.02),
    );
    canvas.drawRRect(base1, rookPaint);
    canvas.drawRRect(base2, rookPaint);
    canvas.drawPath(tower, rookPaint);
    canvas.drawRRect(collar, rookPaint);
    for (final x in [0.29, 0.45, 0.61]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w * x, h * 0.20, w * 0.10, h * 0.12),
          Radius.circular(w * 0.015),
        ),
        rookPaint,
      );
    }

    // Carved brass helix inside rook tower
    final s1 = Path();
    final s2 = Path();
    const steps = 20;
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final y = h * (0.40 + t * 0.24);
      final xOffset = math.sin(t * math.pi * 2) * w * 0.085;
      final p1 = Offset(w * 0.5 + xOffset, y);
      final p2 = Offset(w * 0.5 - xOffset, y);
      if (i == 0) {
        s1.moveTo(p1.dx, p1.dy);
        s2.moveTo(p2.dx, p2.dy);
      } else {
        s1.lineTo(p1.dx, p1.dy);
        s2.lineTo(p2.dx, p2.dy);
      }
      if (i % 4 == 2) {
        canvas.drawLine(
          p1,
          p2,
          Paint()
            ..color = backgroundColor.withValues(alpha: 0.5)
            ..strokeWidth = math.max(1, w * 0.022),
        );
      }
    }
    canvas.drawPath(
      s2,
      Paint()
        ..color = backgroundColor
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = math.max(1.5, w * 0.042),
    );
    canvas.drawPath(
      s1,
      Paint()
        ..color = accentColor
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = math.max(1.5, w * 0.036),
    );
    canvas.drawCircle(
      Offset(w * 0.5, h * 0.26),
      w * 0.023,
      Paint()..color = accentColor,
    );
  }

  @override
  bool shouldRepaint(covariant _BrandMarkPainter oldDelegate) =>
      oldDelegate.backgroundColor != backgroundColor ||
      oldDelegate.pieceColor != pieceColor ||
      oldDelegate.accentColor != accentColor ||
      oldDelegate.showContainer != showContainer;
}
