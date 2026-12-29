import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/chess_dna_theme.dart';
import '../../domain/dna_profile_engine.dart';

/// Editorial radar chart visualizing scored Chess DNA dimensions (0–100).
class DnaRadarChart extends StatelessWidget {
  const DnaRadarChart({super.key, required this.dimensions, this.size = 248});

  final List<DnaDimension> dimensions;
  final double size;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RadarPainter(
          dimensions: dimensions,
          gridColor: dna.border,
          fillColor: dna.primary.withValues(alpha: 0.22),
          strokeColor: dna.primary,
          dotColor: dna.accent,
          labelStyle: TextStyle(
            fontFamily: ChessDnaTheme.bodyFont,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: dna.inkSecondary,
          ),
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  const _RadarPainter({
    required this.dimensions,
    required this.gridColor,
    required this.fillColor,
    required this.strokeColor,
    required this.dotColor,
    required this.labelStyle,
  });

  final List<DnaDimension> dimensions;
  final Color gridColor;
  final Color fillColor;
  final Color strokeColor;
  final Color dotColor;
  final TextStyle labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final n = dimensions.length;
    if (n < 3) return;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) * 0.34;
    final gridPaint = Paint()
      ..color = gridColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    Offset pointAt(int i, double frac) {
      final angle = -math.pi / 2 + (2 * math.pi * i) / n;
      return Offset(
        center.dx + math.cos(angle) * radius * frac,
        center.dy + math.sin(angle) * radius * frac,
      );
    }

    // Concentric webs (25, 50, 75, 100)
    for (final ring in const [0.25, 0.5, 0.75, 1.0]) {
      final path = Path();
      for (var i = 0; i < n; i++) {
        final p = pointAt(i, ring);
        if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      path.close();
      canvas.drawPath(path, gridPaint);
    }

    // Spokes & labels
    for (var i = 0; i < n; i++) {
      final outer = pointAt(i, 1.0);
      canvas.drawLine(center, outer, gridPaint);
      final labelPos = pointAt(i, 1.27);
      final tp = TextPainter(
        text: TextSpan(text: dimensions[i].shortLabel, style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(labelPos.dx - tp.width / 2, labelPos.dy - tp.height / 2),
      );
    }

    // Player polygon
    final poly = Path();
    final dots = <Offset>[];
    for (var i = 0; i < n; i++) {
      final score = (dimensions[i].score ?? 0).clamp(0, 100) / 100.0;
      final p = pointAt(i, score);
      dots.add(p);
      if (i == 0) {
        poly.moveTo(p.dx, p.dy);
      } else {
        poly.lineTo(p.dx, p.dy);
      }
    }
    poly.close();

    canvas.drawPath(poly, Paint()..color = fillColor);
    canvas.drawPath(
      poly,
      Paint()
        ..color = strokeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round,
    );
    for (final d in dots) {
      canvas.drawCircle(d, 4.0, Paint()..color = dotColor);
      canvas.drawCircle(
        d,
        4.0,
        Paint()
          ..color = strokeColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPainter oldDelegate) =>
      oldDelegate.dimensions != dimensions ||
      oldDelegate.strokeColor != strokeColor ||
      oldDelegate.gridColor != gridColor;
}
