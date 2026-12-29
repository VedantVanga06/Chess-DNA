import 'package:material_ui/material_ui.dart';

import '../../../../core/chess/eval_math.dart';
import '../../../../core/engine/engine_models.dart';
import '../../../../core/theme/chess_dna_theme.dart';

/// Interactive evaluation graph showing advantage swings and critical turning points.
class EvalGraph extends StatelessWidget {
  const EvalGraph({
    super.key,
    required this.plies,
    required this.selectedPly,
    required this.onSelectPly,
    this.height = 76,
  });

  final List<AnalyzedPly> plies;
  final int selectedPly;
  final ValueChanged<int> onSelectPly;
  final double height;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    if (plies.isEmpty) return const SizedBox.shrink();

    return GestureDetector(
      onTapDown: (d) => _pick(context, d.localPosition.dx),
      onHorizontalDragUpdate: (d) => _pick(context, d.localPosition.dx),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(
          painter: _EvalGraphPainter(
            plies: plies,
            selectedPly: selectedPly,
            whiteArea: dna.ink.withValues(alpha: 0.85),
            bgColor: dna.surfaceMuted,
            midlineColor: dna.border,
            cursorColor: dna.primary,
            blunderColor: dna.blunder,
            mistakeColor: dna.mistake,
          ),
        ),
      ),
    );
  }

  void _pick(BuildContext context, double dx) {
    final width = context.size?.width ?? 1;
    if (width <= 0 || plies.isEmpty) return;
    final idx = ((dx / width) * plies.length).floor().clamp(
      0,
      plies.length - 1,
    );
    onSelectPly(plies[idx].ply);
  }
}

class _EvalGraphPainter extends CustomPainter {
  const _EvalGraphPainter({
    required this.plies,
    required this.selectedPly,
    required this.whiteArea,
    required this.bgColor,
    required this.midlineColor,
    required this.cursorColor,
    required this.blunderColor,
    required this.mistakeColor,
  });

  final List<AnalyzedPly> plies;
  final int selectedPly;
  final Color whiteArea;
  final Color bgColor;
  final Color midlineColor;
  final Color cursorColor;
  final Color blunderColor;
  final Color mistakeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(10),
    );
    canvas.save();
    canvas.clipRRect(rrect);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF282E2B),
    );

    final n = plies.length;
    final stepX = n <= 1 ? size.width : size.width / (n - 1);
    final whitePath = Path()..moveTo(0, size.height);
    for (var i = 0; i < n; i++) {
      final p = plies[i];
      final frac = EvalMath.evalBarFraction(cp: p.evalCp, mate: p.evalMate);
      final x = i * stepX;
      final y = size.height * (1.0 - frac);
      whitePath.lineTo(x, y);
    }
    whitePath
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(whitePath, Paint()..color = const Color(0xFFF0ECE2));

    // Equal midline
    canvas.drawLine(
      Offset(0, size.height / 2),
      Offset(size.width, size.height / 2),
      Paint()
        ..color = midlineColor.withValues(alpha: 0.65)
        ..strokeWidth = 1,
    );

    // Turning-point markers (blunders & mistakes)
    for (var i = 0; i < n; i++) {
      final p = plies[i];
      if (p.classification == MoveClassification.blunder ||
          p.classification == MoveClassification.mistake ||
          p.classification == MoveClassification.missedWin) {
        final frac = EvalMath.evalBarFraction(cp: p.evalCp, mate: p.evalMate);
        final c = p.classification == MoveClassification.mistake
            ? mistakeColor
            : blunderColor;
        canvas.drawCircle(
          Offset(i * stepX, size.height * (1.0 - frac)),
          3.2,
          Paint()..color = c,
        );
      }
    }

    // Selected ply cursor
    final selIdx = plies.indexWhere((p) => p.ply == selectedPly);
    if (selIdx >= 0) {
      final x = selIdx * stepX;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        Paint()
          ..color = cursorColor
          ..strokeWidth = 2.0,
      );
    }
    canvas.restore();
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = midlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant _EvalGraphPainter oldDelegate) =>
      oldDelegate.plies != plies || oldDelegate.selectedPly != selectedPly;
}
