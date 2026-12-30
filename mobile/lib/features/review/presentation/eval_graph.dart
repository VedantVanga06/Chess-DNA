import 'package:material_ui/material_ui.dart';

import '../../../../core/chess/chess_utils.dart';
import '../../../../core/chess/eval_math.dart';
import '../../../../core/engine/engine_models.dart';
import '../../../../core/theme/chess_dna_theme.dart';

/// Interactive evaluation graph showing advantage swings and critical turning points.
/// Fixes touch-index alignment and checkmate polarity (`mate == 0`).
class EvalGraph extends StatelessWidget {
  const EvalGraph({
    super.key,
    required this.plies,
    required this.selectedPly,
    required this.onSelectPly,
    this.height = 68,
  });

  final List<AnalyzedPly> plies;
  final int selectedPly;
  final ValueChanged<int> onSelectPly;
  final double height;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    if (plies.isEmpty) return const SizedBox.shrink();

    return Semantics(
      label: 'Evaluation graph across ${plies.length} moves. Tap or drag to jump.',
      child: GestureDetector(
        onTapDown: (d) => _pick(context, d.localPosition.dx),
        onHorizontalDragUpdate: (d) => _pick(context, d.localPosition.dx),
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(
            painter: _EvalGraphPainter(
              plies: plies,
              selectedPly: selectedPly,
              midlineColor: dna.border,
              cursorColor: dna.primary,
              blunderColor: dna.blunder,
              mistakeColor: dna.mistake,
            ),
          ),
        ),
      ),
    );
  }

  void _pick(BuildContext context, double dx) {
    final width = context.size?.width ?? 1;
    if (width <= 0 || plies.isEmpty) return;
    if (plies.length == 1) {
      onSelectPly(plies.first.ply);
      return;
    }
    final ratio = (dx / width).clamp(0.0, 1.0);
    if (ratio < 0.025) {
      onSelectPly(0);
      return;
    }
    final idx = (ratio * (plies.length - 1)).round().clamp(0, plies.length - 1);
    onSelectPly(plies[idx].ply);
  }
}

class _EvalGraphPainter extends CustomPainter {
  const _EvalGraphPainter({
    required this.plies,
    required this.selectedPly,
    required this.midlineColor,
    required this.cursorColor,
    required this.blunderColor,
    required this.mistakeColor,
  });

  final List<AnalyzedPly> plies;
  final int selectedPly;
  final Color midlineColor;
  final Color cursorColor;
  final Color blunderColor;
  final Color mistakeColor;

  double _fracFor(AnalyzedPly p) {
    final cmWinner = p.evalMate == 0 ? checkmateWinnerIsWhite(p.fen) : null;
    return EvalMath.evalBarFraction(
      cp: p.evalCp,
      mate: p.evalMate,
      checkmateWhiteWins: cmWinner,
    );
  }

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
      Paint()..color = const Color(0xFF232926),
    );

    final n = plies.length;
    final stepX = n <= 1 ? size.width : size.width / (n - 1);
    final whitePath = Path()..moveTo(0, size.height);
    for (var i = 0; i < n; i++) {
      final frac = _fracFor(plies[i]);
      whitePath.lineTo(i * stepX, size.height * (1.0 - frac));
    }
    whitePath
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(whitePath, Paint()..color = const Color(0xFFEDEAE1));

    // Equal 0.0 midline
    canvas.drawLine(
      Offset(0, size.height / 2),
      Offset(size.width, size.height / 2),
      Paint()
        ..color = const Color(0x66808A84)
        ..strokeWidth = 1,
    );

    // Critical turning-point dots
    for (var i = 0; i < n; i++) {
      final p = plies[i];
      if (p.classification.isCriticalError) {
        final frac = _fracFor(p);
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
    final selIdx = selectedPly == 0
        ? 0
        : plies.indexWhere((p) => p.ply == selectedPly);
    if (selIdx >= 0) {
      final x = selectedPly == 0 ? 1.0 : selIdx * stepX;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        Paint()
          ..color = cursorColor
          ..strokeWidth = 2.2,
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
