import 'package:dartchess/dartchess.dart';

import '../chess/chess_utils.dart';
import '../chess/eval_math.dart';
import '../network/api_client.dart';
import 'engine_models.dart';
import 'engine_service.dart';

/// Progress callback emitted after each analyzed ply.
typedef AnalysisProgressCallback = void Function(
  int completedPlies,
  int totalPlies,
  AnalyzedPly ply,
);

/// Runs move-by-move analysis over a game PGN using any [EngineService].
///
/// Produces verified evaluations, win-probability losses, move classifications,
/// phase tags, accuracy summaries, and transparent contextual explanations.
class GameAnalysisRunner {
  GameAnalysisRunner(this._engine);

  final EngineService _engine;

  Future<GameAnalysisResult> analyzeGame({
    required String gameId,
    required String pgn,
    required AnalysisMode mode,
    int bookExitPly = 0,
    CancelToken? cancelToken,
    AnalysisProgressCallback? onProgress,
  }) async {
    final moves = parsePgnMainline(pgn);
    if (moves.isEmpty) {
      throw const AppException(
        'This game has no legal move list (PGN) available to analyze.',
        code: 'empty_pgn',
      );
    }

    await _engine.initialize();
    final analyzed = <AnalyzedPly>[];
    final whiteAcc = <double>[];
    final blackAcc = <double>[];

    // Evaluate starting position (or reuse previous after-move evaluation to halve engine calls!).
    EngineEvaluation? prevEvalWhite;

    for (var i = 0; i < moves.length; i++) {
      if (cancelToken?.isCancelled ?? false) {
        throw const AppException('Analysis cancelled.', code: 'cancelled');
      }
      final move = moves[i];
      final posBefore = tryParseFen(move.fenBefore);
      final posAfter = tryParseFen(move.fenAfter);
      if (posBefore == null || posAfter == null) continue;

      final isWhiteMove = move.side == Side.white;
      final isBook = move.ply <= bookExitPly && bookExitPly > 0;
      final phase = classifyPhase(
        pos: posBefore,
        ply: move.ply,
        bookExitPly: bookExitPly > 0 ? bookExitPly : 14,
      );

      // Evaluate position BEFORE move if not already cached from previous ply
      if (prevEvalWhite == null) {
        final rawBefore = await _engine.evaluatePosition(
          move.fenBefore,
          depth: mode.depth,
          moveTimeCapMs: mode.moveTimeCapMs,
          cancelToken: cancelToken,
        );
        prevEvalWhite = isWhiteMove ? rawBefore : rawBefore.negated();
      }

      // Skip deep eval if game is already over after move (checkmate/stalemate)
      EngineEvaluation afterEvalWhite;
      if (posAfter.isCheckmate) {
        // Side that just moved delivered checkmate
        afterEvalWhite = EngineEvaluation(
          depth: mode.depth,
          bestMoveUci: '',
          pvUci: '',
          mate: isWhiteMove ? 0 : 0, // handled explicitly below
        );
      } else if (posAfter.isStalemate || posAfter.isInsufficientMaterial) {
        afterEvalWhite = const EngineEvaluation(
          depth: 0,
          bestMoveUci: '',
          pvUci: '',
          cp: 0,
        );
      } else {
        final rawAfter = await _engine.evaluatePosition(
          move.fenAfter,
          depth: mode.depth,
          moveTimeCapMs: mode.moveTimeCapMs,
          cancelToken: cancelToken,
        );
        // Side to move in fenAfter is opposite of move.side
        afterEvalWhite = isWhiteMove ? rawAfter.negated() : rawAfter;
      }

      final bestUci = prevEvalWhite.bestMoveUci.isNotEmpty
          ? prevEvalWhite.bestMoveUci
          : null;
      final bestSan = bestUci != null ? uciToSan(posBefore, bestUci) : null;
      final playedBest = bestUci != null && bestUci == move.uci;

      final double winBeforeMover;
      final double winAfterMover;
      int? whiteEvalCp = afterEvalWhite.cp;
      int? whiteEvalMate = afterEvalWhite.mate;

      if (posAfter.isCheckmate) {
        whiteEvalCp = null;
        whiteEvalMate = isWhiteMove ? 0 : 0;
        winBeforeMover = isWhiteMove
            ? EvalMath.cpToWinPct(prevEvalWhite.cp, mate: prevEvalWhite.mate)
            : 100.0 -
                  EvalMath.cpToWinPct(
                    prevEvalWhite.cp,
                    mate: prevEvalWhite.mate,
                  );
        winAfterMover = 100.0;
      } else {
        final wbWhite = EvalMath.cpToWinPct(
          prevEvalWhite.cp,
          mate: prevEvalWhite.mate,
        );
        final waWhite = EvalMath.cpToWinPct(
          afterEvalWhite.cp,
          mate: afterEvalWhite.mate,
        );
        winBeforeMover = isWhiteMove ? wbWhite : 100.0 - wbWhite;
        winAfterMover = isWhiteMove ? waWhite : 100.0 - waWhite;
      }

      final winLoss = (winBeforeMover - winAfterMover).clamp(0.0, 100.0);
      final int? cpLoss;
      if (prevEvalWhite.cp != null && afterEvalWhite.cp != null) {
        final delta = isWhiteMove
            ? (prevEvalWhite.cp! - afterEvalWhite.cp!)
            : (afterEvalWhite.cp! - prevEvalWhite.cp!);
        cpLoss = delta > 0 ? delta : 0;
      } else {
        cpLoss = null;
      }

      final mateBeforeMover = prevEvalWhite.mate == null
          ? null
          : (isWhiteMove ? prevEvalWhite.mate! : -prevEvalWhite.mate!);
      final mateAfterMover = posAfter.isCheckmate
          ? 0
          : (afterEvalWhite.mate == null
                ? null
                : (isWhiteMove ? afterEvalWhite.mate! : -afterEvalWhite.mate!));

      final classification = posAfter.isCheckmate
          ? MoveClassification.best
          : EvalMath.classifyMove(
              winPctBefore: winBeforeMover,
              winPctAfter: winAfterMover,
              isBestMove: playedBest,
              isBookMove: isBook,
              mateBefore: mateBeforeMover,
              mateAfter: mateAfterMover,
            );

      final moveAcc = isBook ? 100.0 : EvalMath.winPctLossToAccuracy(winLoss);
      if (!isBook) {
        if (isWhiteMove) {
          whiteAcc.add(moveAcc);
        } else {
          blackAcc.add(moveAcc);
        }
      }

      final explanation = _buildExplanation(
        posBefore: posBefore,
        posAfter: posAfter,
        playedUci: move.uci,
        playedSan: move.san,
        playedBest: playedBest,
        bestSan: bestSan,
        bestUci: bestUci,
        pvUci: prevEvalWhite.pvUci,
        classification: classification,
        winPctBefore: winBeforeMover,
        winPctAfter: winAfterMover,
        cpLoss: cpLoss,
        mateAfterMover: mateAfterMover,
        mateBeforeMover: mateBeforeMover,
        phase: phase,
      );

      final record = AnalyzedPly(
        gameId: gameId,
        ply: move.ply,
        fen: move.fenAfter,
        playedUci: move.uci,
        playedSan: move.san,
        bestUci: bestUci,
        bestSan: bestSan,
        evalCp: whiteEvalCp,
        evalMate: posAfter.isCheckmate ? 0 : whiteEvalMate,
        bestEvalCp: prevEvalWhite.cp,
        bestEvalMate: prevEvalWhite.mate,
        winPctBefore: winBeforeMover,
        winPctAfter: winAfterMover,
        winPctLoss: winLoss,
        cpLoss: cpLoss,
        classification: classification,
        pvUci: prevEvalWhite.pvUci.isNotEmpty ? prevEvalWhite.pvUci : null,
        phase: phase,
        clockSeconds: move.clockSeconds,
        depth: afterEvalWhite.depth > 0
            ? afterEvalWhite.depth
            : prevEvalWhite.depth,
        source: 'stockfish',
        explanation: explanation,
      );

      analyzed.add(record);
      onProgress?.call(i + 1, moves.length, record);
      prevEvalWhite = afterEvalWhite;
    }

    return GameAnalysisResult(
      gameId: gameId,
      plies: analyzed,
      depth: mode.depth,
      mode: mode,
      whiteAccuracy: EvalMath.aggregateAccuracy(whiteAcc),
      blackAccuracy: EvalMath.aggregateAccuracy(blackAcc),
    );
  }

  String _buildExplanation({
    required Position posBefore,
    required Position posAfter,
    required String playedUci,
    required String playedSan,
    required bool playedBest,
    required String? bestSan,
    required String? bestUci,
    required String pvUci,
    required MoveClassification classification,
    required double winPctBefore,
    required double winPctAfter,
    required int? cpLoss,
    required int? mateBeforeMover,
    required int? mateAfterMover,
    required GamePhase phase,
  }) {
    if (posAfter.isCheckmate) {
      return '$playedSan delivers checkmate.';
    }
    if (classification == MoveClassification.book) {
      return '$playedSan follows established opening theory.';
    }
    final lossPct = (winPctBefore - winPctAfter).clamp(0.0, 100.0);
    final pvPreview = pvUci.isNotEmpty
        ? formatPvAsSan(posBefore.fen, pvUci, maxMoves: 4)
        : '';

    if (classification == MoveClassification.best) {
      if (playedBest) {
        return pvPreview.isNotEmpty
            ? '$playedSan is Stockfish’s top move (line: $pvPreview).'
            : '$playedSan is Stockfish’s top move.';
      }
      final altNote = bestSan != null && bestSan != playedSan
          ? ' Stockfish slightly prefers $bestSan.'
          : '';
      return '$playedSan performs virtually as well as the top choice.$altNote';
    }
    if (classification == MoveClassification.excellent ||
        classification == MoveClassification.good) {
      if (bestSan != null && bestSan != playedSan && lossPct >= 2.0) {
        return '$playedSan is solid (−${lossPct.toStringAsFixed(1)}% win chance). $bestSan was slightly sharper.';
      }
      return '$playedSan keeps the position on track.';
    }

    // Verified error context — strictly deterministic facts only, never invented.
    final bestPart = bestSan != null && bestSan != playedSan
        ? ' Stronger: $bestSan'
        : '';
    final pvPart = pvPreview.isNotEmpty ? ' ($pvPreview)' : '';
    final cpPart = cpLoss != null && cpLoss > 0
        ? ', ~${(cpLoss / 100).toStringAsFixed(1)} pawns'
        : '';

    if (mateAfterMover != null && mateAfterMover < 0) {
      return 'Engine check: $playedSan allows forced mate in ${mateAfterMover.abs()}.$bestPart$pvPart.';
    }
    if (mateBeforeMover != null &&
        mateBeforeMover > 0 &&
        mateAfterMover == null) {
      return 'Missed forced mate in $mateBeforeMover. $playedSan lets the opponent escape.$bestPart$pvPart.';
    }

    // Deterministic board-verified reasons (checked directly via dartchess).
    final missedCapture = detectMissedFreeCapture(posBefore, bestUci);
    final hungAfter = detectImmediateCaptureLoss(posBefore, posAfter, playedUci);
    final pvGain = pvUci.isNotEmpty
        ? pvMaterialGainForMover(posBefore, pvUci, maxPlies: 4)
        : 0;

    if (hungAfter != null) {
      return '$playedSan $hungAfter (−${lossPct.toStringAsFixed(0)}% win chance$cpPart).$bestPart$pvPart.';
    }
    if (missedCapture != null) {
      return 'Missed opportunity: $missedCapture instead of $playedSan (−${lossPct.toStringAsFixed(0)}% win chance$cpPart).$bestPart$pvPart.';
    }
    if (classification == MoveClassification.missedWin) {
      final matNote = pvGain >= 2 ? ' ($bestSan wins ~+$pvGain material)' : '';
      return 'Missed winning advantage: $playedSan drops win probability by ${lossPct.toStringAsFixed(0)}%$cpPart.$bestPart$matNote$pvPart.';
    }
    if (pvGain >= 2 && bestSan != null && bestSan != playedSan) {
      return '$playedSan loses ~${lossPct.toStringAsFixed(0)}% win chance$cpPart. Engine line $bestSan wins ~$pvGain pts of material$pvPart.';
    }
    final phaseNote = phase == GamePhase.endgame
        ? 'in the endgame'
        : phase == GamePhase.opening
        ? 'in the opening'
        : 'in the middlegame';
    return '${classification.label} $phaseNote: $playedSan drops ~${lossPct.toStringAsFixed(0)}% win chance$cpPart.$bestPart$pvPart.';
  }
}
