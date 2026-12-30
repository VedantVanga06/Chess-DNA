import '../chess/chess_utils.dart';
import '../chess/eval_math.dart';

/// User-selectable Stockfish analysis depth presets tuned for mobile thermals.
enum AnalysisMode {
  quick('Quick', 8, 250, 'Fast scan (~5–10s/game, light battery)'),
  standard('Standard', 12, 550, 'Balanced review (~20–40s/game, moderate)'),
  deep('Deep', 16, 1200, 'Strongest depth (~1–2m/game, battery intensive)');

  const AnalysisMode(
    this.label,
    this.depth,
    this.moveTimeCapMs,
    this.description,
  );
  final String label;
  final int depth;
  final int moveTimeCapMs;
  final String description;

  static AnalysisMode fromName(String? value) => AnalysisMode.values.firstWhere(
    (m) => m.name == value,
    orElse: () => AnalysisMode.quick,
  );
}

/// Hardware-aware tuning parameters for local Stockfish on Android devices.
class EngineConfig {
  const EngineConfig({
    this.threads = 1,
    this.hashMb = 16,
    this.coolDownBetweenGamesMs = 250,
  });

  final int threads;
  final int hashMb;
  final int coolDownBetweenGamesMs;

  static EngineConfig forMode(AnalysisMode mode, {bool batterySaver = true}) {
    if (batterySaver) {
      return EngineConfig(
        threads: 1,
        hashMb: mode == AnalysisMode.deep ? 24 : 16,
        coolDownBetweenGamesMs: mode == AnalysisMode.deep ? 600 : 250,
      );
    }
    return EngineConfig(
      threads: mode == AnalysisMode.deep ? 2 : 1,
      hashMb: mode == AnalysisMode.deep ? 32 : 16,
      coolDownBetweenGamesMs: 150,
    );
  }
}

/// Parsed output of a single Stockfish UCI position evaluation.
/// Scores are always normalized to the **side to move** inside [UciParser],
/// then converted to White's perspective by [GameAnalysisRunner].
class EngineEvaluation {
  const EngineEvaluation({
    required this.depth,
    required this.bestMoveUci,
    required this.pvUci,
    this.cp,
    this.mate,
    this.nodes,
  });

  final int depth;
  final String bestMoveUci;
  final String pvUci;
  final int? cp;
  final int? mate;
  final int? nodes;

  /// Flips score sign (between side-to-move and White's perspective).
  EngineEvaluation negated() => EngineEvaluation(
    depth: depth,
    bestMoveUci: bestMoveUci,
    pvUci: pvUci,
    cp: cp != null ? -cp! : null,
    mate: mate != null ? -mate! : null,
    nodes: nodes,
  );
}

/// Persisted evaluation record for a single ply of a game.
class AnalyzedPly {
  const AnalyzedPly({
    required this.gameId,
    required this.ply,
    required this.fen,
    required this.playedUci,
    required this.playedSan,
    required this.classification,
    required this.phase,
    required this.depth,
    this.bestUci,
    this.bestSan,
    this.evalCp,
    this.evalMate,
    this.bestEvalCp,
    this.bestEvalMate,
    this.winPctBefore,
    this.winPctAfter,
    this.winPctLoss,
    this.cpLoss,
    this.pvUci,
    this.clockSeconds,
    this.source = 'stockfish',
    this.explanation,
  });

  final String gameId;
  final int ply;
  final String fen; // Position AFTER played move
  final String playedUci;
  final String playedSan;
  final String? bestUci;
  final String? bestSan;
  final int? evalCp; // White perspective AFTER played move
  final int? evalMate; // White perspective AFTER played move
  final int? bestEvalCp; // White perspective BEFORE played move (best play)
  final int? bestEvalMate;
  final double? winPctBefore; // Mover perspective
  final double? winPctAfter; // Mover perspective
  final double? winPctLoss; // Mover perspective >= 0
  final int? cpLoss;
  final MoveClassification classification;
  final String? pvUci; // Principal variation from position before played move
  final GamePhase phase;
  final double? clockSeconds;
  final int depth;
  final String source; // 'stockfish' or 'lichess_provider'
  final String? explanation;

  bool get isWhiteMove => ply.isOdd;

  Map<String, Object?> toDbMap() => {
    'game_id': gameId,
    'ply': ply,
    'fen': fen,
    'played_uci': playedUci,
    'played_san': playedSan,
    'best_uci': bestUci,
    'best_san': bestSan,
    'eval_cp': evalCp,
    'eval_mate': evalMate,
    'best_eval_cp': bestEvalCp,
    'best_eval_mate': bestEvalMate,
    'win_pct_before': winPctBefore,
    'win_pct_after': winPctAfter,
    'win_pct_loss': winPctLoss,
    'cp_loss': cpLoss,
    'classification': classification.name,
    'pv_uci': pvUci,
    'phase': phase.name,
    'clock_seconds': clockSeconds,
    'depth': depth,
    'source': source,
    'explanation': explanation,
  };

  factory AnalyzedPly.fromDbMap(Map<String, Object?> map) => AnalyzedPly(
    gameId: map['game_id']! as String,
    ply: map['ply']! as int,
    fen: map['fen']! as String,
    playedUci: map['played_uci']! as String,
    playedSan: map['played_san']! as String,
    bestUci: map['best_uci'] as String?,
    bestSan: map['best_san'] as String?,
    evalCp: map['eval_cp'] as int?,
    evalMate: map['eval_mate'] as int?,
    bestEvalCp: map['best_eval_cp'] as int?,
    bestEvalMate: map['best_eval_mate'] as int?,
    winPctBefore: (map['win_pct_before'] as num?)?.toDouble(),
    winPctAfter: (map['win_pct_after'] as num?)?.toDouble(),
    winPctLoss: (map['win_pct_loss'] as num?)?.toDouble(),
    cpLoss: map['cp_loss'] as int?,
    classification: MoveClassification.fromName(
      map['classification']! as String,
    ),
    pvUci: map['pv_uci'] as String?,
    phase: GamePhase.values.firstWhere(
      (p) => p.name == (map['phase'] as String?),
      orElse: () => GamePhase.middlegame,
    ),
    clockSeconds: (map['clock_seconds'] as num?)?.toDouble(),
    depth: (map['depth'] as int?) ?? 0,
    source: (map['source'] as String?) ?? 'stockfish',
    explanation: map['explanation'] as String?,
  );
}

/// Summary returned after running full engine analysis on a game.
class GameAnalysisResult {
  const GameAnalysisResult({
    required this.gameId,
    required this.plies,
    required this.depth,
    required this.mode,
    required this.whiteAccuracy,
    required this.blackAccuracy,
  });

  final String gameId;
  final List<AnalyzedPly> plies;
  final int depth;
  final AnalysisMode mode;
  final double whiteAccuracy;
  final double blackAccuracy;
}
