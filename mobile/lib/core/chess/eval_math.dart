import 'dart:math' as math;

/// Move quality classification derived from win-probability loss.
enum MoveClassification {
  book('Book', 'Theory'),
  best('Best', 'Top engine choice'),
  excellent('Excellent', 'Negligible loss'),
  good('Good', 'Solid practical move'),
  inaccuracy('Inaccuracy', 'Small missed chance'),
  mistake('Mistake', 'Meaningful error'),
  blunder('Blunder', 'Severe swing'),
  missedWin('Missed win', 'Missed winning chance');

  const MoveClassification(this.label, this.shortHelp);
  final String label;
  final String shortHelp;

  bool get isError =>
      this == inaccuracy ||
      this == mistake ||
      this == blunder ||
      this == missedWin;

  bool get isCriticalError =>
      this == mistake || this == blunder || this == missedWin;

  String get symbol => switch (this) {
    book => '',
    best => '!',
    excellent => '!',
    good => '',
    inaccuracy => '?!',
    mistake => '?',
    blunder => '??',
    missedWin => '??',
  };

  static MoveClassification fromName(String name) => MoveClassification.values
      .firstWhere((e) => e.name == name, orElse: () => MoveClassification.good);
}

/// Evaluation math using Lichess's published open win-probability curve.
///
/// NOTE: This is explicitly NOT identical to Chess.com's proprietary CAPS
/// accuracy score. We document the exact formulas in `docs/ARCHITECTURE.md`
/// and in the app's Analytics disclaimer sheet.
class EvalMath {
  EvalMath._();

  /// Converts a centipawn evaluation (mover or white perspective) to 0..100 win%.
  ///
  /// When [mate] is `0` (checkmate already delivered), pass [checkmateWhiteWins]
  /// (or [isWhiteMove]) so the score maps to `100.0` (White delivered mate) or
  /// `0.0` (Black delivered mate) instead of an ambiguous `50.0`.
  ///
  /// Formula: `50 + 50 * (2 / (1 + exp(-0.00368208 * cp)) - 1)`.
  static double cpToWinPct(int? cp, {int? mate, bool? checkmateWhiteWins}) {
    if (mate != null) {
      if (mate > 0) return 100.0;
      if (mate < 0) return 0.0;
      if (checkmateWhiteWins == true) return 100.0;
      if (checkmateWhiteWins == false) return 0.0;
      return 50.0;
    }
    if (checkmateWhiteWins == true) return 100.0;
    if (checkmateWhiteWins == false) return 0.0;
    if (cp == null) return 50.0;
    final clamped = cp.clamp(-2000, 2000);
    return 50.0 + 50.0 * (2.0 / (1.0 + math.exp(-0.00368208 * clamped)) - 1.0);
  }

  /// Converts a single move's win-probability loss (0..100) into 0..100 accuracy.
  ///
  /// Formula: `clamp(103.1668 * exp(-0.04354 * loss) - 3.1669, 0, 100)`.
  static double winPctLossToAccuracy(double loss) {
    if (loss <= 0) return 100.0;
    final value = 103.1668 * math.exp(-0.04354 * loss) - 3.1669;
    return value.clamp(0.0, 100.0);
  }

  /// Aggregates per-move accuracy values using a conservative mean.
  static double aggregateAccuracy(List<double> moveAccuracies) {
    if (moveAccuracies.isEmpty) return 0.0;
    final sum = moveAccuracies.fold<double>(0.0, (a, b) => a + b);
    return (sum / moveAccuracies.length).clamp(0.0, 100.0);
  }

  /// Classifies a move from the mover's perspective.
  static MoveClassification classifyMove({
    required double winPctBefore,
    required double winPctAfter,
    required bool isBestMove,
    required bool isBookMove,
    int? mateBefore,
    int? mateAfter,
  }) {
    if (isBookMove) return MoveClassification.book;
    // Delivering checkmate is always the best move.
    if (mateAfter == 0) return MoveClassification.best;
    final loss = (winPctBefore - winPctAfter).clamp(0.0, 100.0);
    if (isBestMove || (loss <= 1.5 && !(mateBefore != null && mateBefore > 0 && mateAfter == null))) {
      return MoveClassification.best;
    }
    // Dropping a forced mate or walking into one is always a critical error.
    if ((mateBefore != null &&
            mateBefore > 0 &&
            mateAfter != null &&
            mateAfter < 0) ||
        (mateBefore == null &&
            mateAfter != null &&
            mateAfter < 0 &&
            winPctBefore >= 35)) {
      return MoveClassification.blunder;
    }
    if (mateBefore != null && mateBefore > 0 && mateAfter == null) {
      return winPctAfter < 65.0
          ? MoveClassification.blunder
          : MoveClassification.missedWin;
    }
    if (winPctBefore >= 72.0 && winPctAfter <= 56.0 && loss >= 16.0) {
      return MoveClassification.missedWin;
    }
    if (loss > 20.0) return MoveClassification.blunder;
    if (loss > 12.0) return MoveClassification.mistake;
    if (loss > 6.0) return MoveClassification.inaccuracy;
    if (loss > 3.5) return MoveClassification.good;
    return MoveClassification.excellent;
  }

  /// Formats a white-perspective evaluation score for badges and eval bar labels.
  static String formatScore({
    int? cp,
    int? mate,
    bool isAvailable = true,
    bool? checkmateWhiteWins,
  }) {
    if (checkmateWhiteWins != null) {
      return checkmateWhiteWins ? '1-0' : '0-1';
    }
    if (mate != null) {
      if (mate == 0) return '#';
      return mate > 0 ? 'M$mate' : '-M${mate.abs()}';
    }
    if (!isAvailable || cp == null) return '—';
    final pawns = cp / 100.0;
    if (pawns.abs() < 0.05) return '0.0';
    return pawns > 0
        ? '+${pawns.toStringAsFixed(1)}'
        : pawns.toStringAsFixed(1);
  }

  /// Normalizes a white-perspective score to 0.0 (Black winning) .. 1.0 (White winning).
  static double evalBarFraction({
    int? cp,
    int? mate,
    bool? checkmateWhiteWins,
  }) {
    if (checkmateWhiteWins == true) return 1.0;
    if (checkmateWhiteWins == false) return 0.0;
    return (cpToWinPct(
              cp,
              mate: mate,
              checkmateWhiteWins: checkmateWhiteWins,
            ) /
            100.0)
        .clamp(0.04, 0.96);
  }

  /// Updates an Elo-style puzzle rating after an attempt.
  ///
  /// Uses a slightly higher K-factor (`K=42`) while provisional (<10 attempts)
  /// so beginners and advanced players calibrate rapidly without hardcoding 1200.
  static int updatePuzzleRating({
    required int playerRating,
    required int puzzleRating,
    required bool solved,
    bool usedHint = false,
    bool isProvisional = false,
  }) {
    final expected =
        1.0 / (1.0 + math.pow(10.0, (puzzleRating - playerRating) / 400.0));
    final actual = solved ? (usedHint ? 0.6 : 1.0) : 0.0;
    final k = isProvisional ? 42.0 : 28.0;
    final next = (playerRating + k * (actual - expected)).round();
    return next.clamp(400, 3000);
  }
}
