import 'dart:math' as math;

import '../../../core/chess/chess_utils.dart';
import '../../../core/chess/eval_math.dart';
import '../../../core/engine/engine_models.dart';
import '../../../core/models/domain_models.dart';

enum EvidenceConfidence {
  insufficient('Insufficient data'),
  low('Low confidence'),
  medium('Moderate'),
  high('High confidence');

  const EvidenceConfidence(this.label);
  final String label;
}

class DnaDimension {
  const DnaDimension({
    required this.id,
    required this.label,
    required this.shortLabel,
    required this.confidence,
    required this.sampleCount,
    required this.requiredSample,
    required this.coverageText,
    required this.formulaSummary,
    required this.insight,
    this.score,
  });

  final String id;
  final String label;
  final String shortLabel;
  final double? score; // null when insufficient evidence
  final EvidenceConfidence confidence;
  final int sampleCount;
  final int requiredSample;
  final String coverageText;
  final String formulaSummary;
  final String insight;

  bool get hasEvidence =>
      score != null && confidence != EvidenceConfidence.insufficient;

  /// Direct in-app drill or lesson route mapped strictly to this dimension.
  String get actionRoute => switch (id) {
    'tactical' => '/practice/solve?theme=fork',
    'opening' => '/analyze?tab=openings',
    'middlegame' => '/learn/lesson/m1_structures',
    'endgame' => '/practice/solve?theme=endgame',
    'defense' => '/practice/solve?theme=defensiveMove',
    'consistency' => '/coach',
    'time' => '/learn/lesson/p1_time',
    'attack' => '/practice/solve?theme=mateIn2',
    _ => '/practice',
  };

  String get actionLabel => switch (id) {
    'tactical' => 'Drill tactics',
    'opening' => 'Inspect openings',
    'middlegame' => 'Open strategy lesson',
    'endgame' => 'Drill endgames',
    'defense' => 'Practice defense',
    'consistency' => 'Open routine',
    'time' => 'Pacing lesson',
    'attack' => 'Drill forcing lines',
    _ => 'Practice',
  };

  String get plainMeaning => switch (id) {
    'tactical' => 'Spotting threats, forks, pins, and avoiding hanging pieces.',
    'opening' => 'Accuracy in the first phase after leaving opening theory.',
    'middlegame' => 'Finding sound plans when most pieces remain on the board.',
    'endgame' => 'Converting advantages or defending draws with fewer pieces.',
    'defense' => 'Holding your ground accurately when the evaluation is worse.',
    'consistency' => 'How steady your accuracy stays from game to game.',
    'time' => 'Avoiding timeouts and rushing blunders under low clock.',
    'attack' => 'Closing out winning positions cleanly without throwing them away.',
    _ => '',
  };
}

class PlayerDnaProfile {
  const PlayerDnaProfile({
    required this.dimensions,
    required this.analyzedGamesCount,
    required this.totalGamesCount,
    required this.puzzleAttemptsCount,
    required this.strengths,
    required this.priorities,
  });

  final List<DnaDimension> dimensions;
  final int analyzedGamesCount;
  final int totalGamesCount;
  final int puzzleAttemptsCount;
  final List<DnaDimension> strengths;
  final List<DnaDimension> priorities;

  List<DnaDimension> get scoredDimensions =>
      dimensions.where((d) => d.hasEvidence).toList(growable: false);

  bool get canShowRadar => scoredDimensions.length >= 4;
}

/// Computes an explainable 8-dimension Chess DNA profile strictly from real evidence.
class DnaProfileEngine {
  DnaProfileEngine._();

  static PlayerDnaProfile compute({
    required List<GameRecord> games,
    required List<AnalyzedPly> analyzedPlies,
    required int puzzleAttempts,
    required double puzzleAccuracyPct, // 0..100
  }) {
    final gameById = {for (final g in games) g.id: g};
    final analyzedGames = games.where((g) => g.isAnalyzed).toList();

    // Filter plies belonging to the user's own moves
    final playerPlies = <AnalyzedPly>[];
    for (final p in analyzedPlies) {
      final g = gameById[p.gameId];
      if (g == null) continue;
      final isPlayer = (g.playerColor == 'white')
          ? p.isWhiteMove
          : !p.isWhiteMove;
      if (isPlayer) playerPlies.add(p);
    }

    double phaseScore(GamePhase phase) {
      final nonBook = playerPlies
          .where(
            (p) =>
                p.phase == phase && p.classification != MoveClassification.book,
          )
          .toList();
      if (nonBook.isEmpty) return 0;
      final accs = nonBook
          .map((p) => EvalMath.winPctLossToAccuracy(p.winPctLoss ?? 0))
          .toList();
      return EvalMath.aggregateAccuracy(accs);
    }

    EvidenceConfidence confFor(int n, int minN, int medN, int highN) {
      if (n < minN) return EvidenceConfidence.insufficient;
      if (n >= highN) return EvidenceConfidence.high;
      if (n >= medN) return EvidenceConfidence.medium;
      return EvidenceConfidence.low;
    }

    // 1. Tactical Awareness
    final nonBookPlies = playerPlies
        .where((p) => p.classification != MoveClassification.book)
        .toList();
    final blunders = nonBookPlies
        .where((p) => p.classification == MoveClassification.blunder)
        .length;
    final tacSamples = analyzedGames.length >= 2 || puzzleAttempts >= 10
        ? math.max(analyzedGames.length, puzzleAttempts ~/ 5)
        : 0;
    DnaDimension tactical;
    if (puzzleAttempts < 10 && analyzedGames.length < 3) {
      tactical = DnaDimension(
        id: 'tactical',
        label: 'Tactical Awareness',
        shortLabel: 'Tactics',
        score: null,
        confidence: EvidenceConfidence.insufficient,
        sampleCount: puzzleAttempts,
        requiredSample: 10,
        coverageText:
            '$puzzleAttempts / 10 puzzle attempts or ${analyzedGames.length} / 3 analyzed games',
        formulaSummary: 'Blends puzzle solve rate with non-opening blunder frequency per 100 moves.',
        insight: 'Complete 10 puzzles or analyze 3 games with Stockfish to measure tactical sharpness.',
      );
    } else {
      final components = <double>[];
      if (puzzleAttempts >= 10) components.add(puzzleAccuracyPct);
      if (nonBookPlies.length >= 20) {
        final blunderPer100 = (blunders / nonBookPlies.length) * 100.0;
        components.add((100.0 - blunderPer100 * 6.5).clamp(15.0, 98.0));
      }
      final sc = components.reduce((a, b) => a + b) / components.length;
      tactical = DnaDimension(
        id: 'tactical',
        label: 'Tactical Awareness',
        shortLabel: 'Tactics',
        score: sc,
        confidence: confFor(tacSamples, 2, 6, 14),
        sampleCount: puzzleAttempts + nonBookPlies.length,
        requiredSample: 10,
        coverageText:
            '$puzzleAttempts puzzles · $blunders blunders in ${nonBookPlies.length} moves',
        formulaSummary: 'Mean of puzzle accuracy and blunder-avoidance score (100 - 6.5 × blunders/100).',
        insight: sc >= 72
            ? 'Strong pattern recognition across your recent puzzles and moves.'
            : 'Focus on forcing checks, captures, and hanging pieces before committing.',
      );
    }

    // 2. Opening Execution
    final openingPlies = playerPlies
        .where((p) => p.phase == GamePhase.opening)
        .toList();
    final opConf = confFor(analyzedGames.length, 3, 8, 20);
    final openingDim = DnaDimension(
      id: 'opening',
      label: 'Opening Execution',
      shortLabel: 'Opening',
      score: opConf == EvidenceConfidence.insufficient || openingPlies.isEmpty
          ? null
          : phaseScore(GamePhase.opening),
      confidence: openingPlies.isEmpty
          ? EvidenceConfidence.insufficient
          : opConf,
      sampleCount: analyzedGames.length,
      requiredSample: 3,
      coverageText:
          '${analyzedGames.length} analyzed games (${openingPlies.length} opening moves)',
      formulaSummary: 'Mean move accuracy (win% loss curve) during opening moves excluding book moves.',
      insight: opConf == EvidenceConfidence.insufficient
          ? 'Analyze at least 3 games to evaluate your early-game accuracy.'
          : 'Measures how cleanly you navigate the transition out of opening theory.',
    );

    // 3. Middlegame Decision-Making
    final midPlies = playerPlies
        .where((p) => p.phase == GamePhase.middlegame)
        .toList();
    final midConf = confFor(
      midPlies.length >= 15 ? analyzedGames.length : 0,
      3,
      8,
      20,
    );
    final middleDim = DnaDimension(
      id: 'middlegame',
      label: 'Middlegame Decisions',
      shortLabel: 'Middle',
      score: midConf == EvidenceConfidence.insufficient
          ? null
          : phaseScore(GamePhase.middlegame),
      confidence: midConf,
      sampleCount: analyzedGames.length,
      requiredSample: 3,
      coverageText:
          '${midPlies.length} middlegame moves across ${analyzedGames.length} games',
      formulaSummary:
          'Mean move accuracy (win% loss curve) across middlegame moves.',
      insight: midConf == EvidenceConfidence.insufficient
          ? 'Need ≥3 analyzed games with middlegame positions.'
          : 'Tracks positional discipline and candidate-move selection when pieces crowd the board.',
    );

    // 4. Endgame Technique
    final endGames = analyzedGames
        .where(
          (g) => playerPlies.any(
            (p) => p.gameId == g.id && p.phase == GamePhase.endgame,
          ),
        )
        .length;
    final endConf = confFor(endGames, 3, 7, 15);
    final endgameDim = DnaDimension(
      id: 'endgame',
      label: 'Endgame Technique',
      shortLabel: 'Endgame',
      score: endConf == EvidenceConfidence.insufficient
          ? null
          : phaseScore(GamePhase.endgame),
      confidence: endConf,
      sampleCount: endGames,
      requiredSample: 3,
      coverageText: '$endGames analyzed games reaching an endgame',
      formulaSummary: 'Mean move accuracy in simplified positions (≤24 non-pawn material or queenless).',
      insight: endConf == EvidenceConfidence.insufficient
          ? 'Analyze at least 3 games that reach an endgame.'
          : 'Shows precision when converting advantages or holding draws with fewer pieces.',
    );

    // 5. Defensive Awareness (moves made when win% before < 38%)
    final defPlies = nonBookPlies
        .where((p) => (p.winPctBefore ?? 50) < 38.0)
        .toList();
    final defConf = confFor(defPlies.length, 12, 35, 80);
    final defScore = defConf == EvidenceConfidence.insufficient
        ? null
        : EvalMath.aggregateAccuracy(
            defPlies
                .map((p) => EvalMath.winPctLossToAccuracy(p.winPctLoss ?? 0))
                .toList(),
          );
    final defDim = DnaDimension(
      id: 'defense',
      label: 'Defensive Awareness',
      shortLabel: 'Defense',
      score: defScore,
      confidence: defConf,
      sampleCount: defPlies.length,
      requiredSample: 12,
      coverageText: '${defPlies.length} defensive moves in worse positions',
      formulaSummary:
          'Accuracy when starting the move with win probability below 38%.',
      insight: defConf == EvidenceConfidence.insufficient
          ? 'Analyze more challenging positions to measure defensive resilience.'
          : 'Evaluates your ability to find sturdy resistance under pressure.',
    );

    // 6. Consistency (low variance in accuracy or result swings)
    DnaDimension consistency;
    if (games.length < 5) {
      consistency = DnaDimension(
        id: 'consistency',
        label: 'Consistency',
        shortLabel: 'Steady',
        score: null,
        confidence: EvidenceConfidence.insufficient,
        sampleCount: games.length,
        requiredSample: 5,
        coverageText: '${games.length} / 5 games needed',
        formulaSummary: 'Inverse volatility of game accuracy (or result sequence if unanalyzed).',
        insight: 'Import at least 5 games to measure form stability.',
      );
    } else if (analyzedGames.length >= 4) {
      final accs = analyzedGames.map((g) => g.playerAccuracy ?? 50).toList();
      final mean = accs.reduce((a, b) => a + b) / accs.length;
      final variance =
          accs.map((x) => math.pow(x - mean, 2)).reduce((a, b) => a + b) /
          accs.length;
      final std = math.sqrt(variance);
      final sc = (100.0 - std * 2.2).clamp(20.0, 96.0);
      consistency = DnaDimension(
        id: 'consistency',
        label: 'Consistency',
        shortLabel: 'Steady',
        score: sc,
        confidence: confFor(analyzedGames.length, 4, 10, 20),
        sampleCount: analyzedGames.length,
        requiredSample: 4,
        coverageText:
            'σ = ${std.toStringAsFixed(1)}% across ${analyzedGames.length} analyzed games',
        formulaSummary: '100 - 2.2 × standard deviation of per-game accuracy.',
        insight: std < 10
            ? 'Very steady play from game to game.'
            : 'Large accuracy swings suggest occasional tilt or rushing.',
      );
    } else {
      // Fallback strictly from result stability (explicitly labeled as low confidence)
      final vals = games
          .take(30)
          .map(
            (g) => g.result == 'win' ? 1.0 : (g.result == 'draw' ? 0.5 : 0.0),
          )
          .toList();
      var flips = 0;
      for (var i = 1; i < vals.length; i++) {
        if ((vals[i] - vals[i - 1]).abs() >= 1.0) flips += 1;
      }
      final flipRate = vals.length <= 1 ? 0.5 : flips / (vals.length - 1);
      final sc = (100.0 - flipRate * 55.0).clamp(30.0, 90.0);
      consistency = DnaDimension(
        id: 'consistency',
        label: 'Consistency',
        shortLabel: 'Steady',
        score: sc,
        confidence: EvidenceConfidence.low,
        sampleCount: games.length,
        requiredSample: 5,
        coverageText:
            'Result stability over ${vals.length} games (analyze for accuracy volatility)',
        formulaSummary: 'Based on W/L alternation until ≥4 games are analyzed with Stockfish.',
        insight: 'Run Stockfish analysis on more games for a stronger consistency estimate.',
      );
    }

    // 7. Time Management (requires ≥5 games with clock data)
    final clockGames = games
        .where((g) => g.clocksJson != null && g.clocksJson!.isNotEmpty)
        .length;
    final tmConf = confFor(clockGames, 5, 15, 35);
    double? tmScore;
    if (tmConf != EvidenceConfidence.insufficient) {
      // Estimate from blunder rate under low clock if analyzed, otherwise from low-clock game share
      final clockMoves = playerPlies
          .where((p) => p.clockSeconds != null)
          .toList();
      if (clockMoves.length >= 15) {
        final lowMoves = clockMoves.where((p) => p.clockSeconds! < 20).toList();
        final lowBlunders = lowMoves
            .where((p) => p.classification == MoveClassification.blunder)
            .length;
        final rate = lowMoves.isEmpty ? 0.0 : lowBlunders / lowMoves.length;
        tmScore =
            (92.0 - rate * 180.0 - (lowMoves.length / clockMoves.length) * 35.0)
                .clamp(25.0, 96.0);
      } else {
        final nonLoss = games
            .where((g) => g.clocksJson != null && g.termination != 'timeout')
            .length;
        tmScore = (nonLoss / clockGames * 90.0).clamp(30.0, 95.0);
      }
    }
    final timeDim = DnaDimension(
      id: 'time',
      label: 'Time Management',
      shortLabel: 'Clock',
      score: tmScore,
      confidence: tmConf,
      sampleCount: clockGames,
      requiredSample: 5,
      coverageText: '$clockGames games with clock timestamps',
      formulaSummary: 'Evaluates timeout avoidance and blunder frequency under low clock (<20s).',
      insight: tmConf == EvidenceConfidence.insufficient
          ? 'Import games with clock data (e.g. Lichess or Chess.com PGN) to score clock habits.'
          : 'Measures how well you pace critical decisions without running dry.',
    );

    // 8. Attacking Effectiveness (moves starting with win% >= 65% + missed wins penalty)
    final atkPlies = nonBookPlies
        .where((p) => (p.winPctBefore ?? 50) >= 65.0)
        .toList();
    final atkConf = confFor(atkPlies.length, 12, 35, 80);
    double? atkScore;
    if (atkConf != EvidenceConfidence.insufficient) {
      final missed = atkPlies
          .where((p) => p.classification == MoveClassification.missedWin)
          .length;
      final base = EvalMath.aggregateAccuracy(
        atkPlies
            .map((p) => EvalMath.winPctLossToAccuracy(p.winPctLoss ?? 0))
            .toList(),
      );
      atkScore = (base - (missed / atkPlies.length) * 50.0).clamp(20.0, 98.0);
    }
    final attackDim = DnaDimension(
      id: 'attack',
      label: 'Attacking Conversion',
      shortLabel: 'Attack',
      score: atkScore,
      confidence: atkConf,
      sampleCount: atkPlies.length,
      requiredSample: 12,
      coverageText: '${atkPlies.length} attacking/winning moves analyzed',
      formulaSummary: 'Accuracy when holding ≥65% win probability minus missed-win penalties.',
      insight: atkConf == EvidenceConfidence.insufficient
          ? 'Need more analyzed games with winning chances to measure conversion.'
          : 'Tracks whether you close out strong attacks and clear advantages cleanly.',
    );

    final dims = [
      tactical,
      openingDim,
      middleDim,
      endgameDim,
      defDim,
      consistency,
      timeDim,
      attackDim,
    ];
    final scored = dims.where((d) => d.hasEvidence).toList()
      ..sort((a, b) => (b.score ?? 0).compareTo(a.score ?? 0));

    return PlayerDnaProfile(
      dimensions: dims,
      analyzedGamesCount: analyzedGames.length,
      totalGamesCount: games.length,
      puzzleAttemptsCount: puzzleAttempts,
      strengths: scored.take(2).toList(growable: false),
      priorities: scored.length >= 2
          ? scored.reversed.take(2).toList(growable: false)
          : const [],
    );
  }
}
