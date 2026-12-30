import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/chess/chess_utils.dart';
import '../../../core/chess/eval_math.dart';
import '../../../core/engine/engine_asset_manager.dart';
import '../../../core/engine/engine_models.dart';
import '../../../core/engine/game_analysis_runner.dart';
import '../../../core/models/domain_models.dart';
import '../../../core/network/api_client.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/board_themes.dart';
import '../../../core/theme/chess_dna_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import 'eval_graph.dart';

/// Interactive Game Review V0.2.
///
/// Key correctness fix: never overlays `posBefore`'s `bestUci` arrow onto `posAfter`.
/// Every rendered arrow is verified legal on the exact currently displayed `Position`.
class GameReviewScreen extends ConsumerStatefulWidget {
  const GameReviewScreen({
    super.key,
    required this.gameId,
    this.autoStartAnalysis = false,
  });

  final String gameId;
  final bool autoStartAnalysis;

  @override
  ConsumerState<GameReviewScreen> createState() => _GameReviewScreenState();
}

class _GameReviewScreenState extends ConsumerState<GameReviewScreen> {
  GameRecord? _game;
  List<ParsedMove> _moves = const [];
  List<AnalyzedPly> _analysis = const [];
  Map<int, AnalyzedPly> _analysisByPly = const {};
  int _currentPly = 0; // 0 = starting position; k = position AFTER move k
  bool _previewingBestBefore = false;
  Side _orientation = Side.white;
  bool _loading = true;
  bool _analyzing = false;
  int _progressDone = 0;
  int _progressTotal = 0;
  String? _analysisError;
  CancelToken? _cancelToken;
  bool _retryMode = false;
  String? _retryFeedback;
  bool _showBestArrow = true;
  bool _showEngineDetails = false;
  late ChessboardController _boardCtrl;

  @override
  void initState() {
    super.initState();
    _boardCtrl = ChessboardController(game: _emptyGameData());
    _load();
  }

  @override
  void dispose() {
    _cancelToken?.cancel();
    _boardCtrl.dispose();
    super.dispose();
  }

  GameData _emptyGameData() => GameData(
    fen: Chess.initial.fen,
    playerSide: PlayerSide.none,
    sideToMove: Side.white,
    validMoves: const {},
  );

  Future<void> _load() async {
    final repo = ref.read(gameRepositoryProvider);
    final game = await repo.getGameById(widget.gameId);
    if (!mounted) return;
    if (game == null) {
      setState(() => _loading = false);
      return;
    }
    final moves = parsePgnMainline(game.pgn ?? '');
    final saved = await repo.getGameAnalysis(game.id);
    if (!mounted) return;
    setState(() {
      _game = game;
      _moves = moves;
      _analysis = saved;
      _analysisByPly = {for (final p in saved) p.ply: p};
      _orientation = game.playerColor == 'black' ? Side.black : Side.white;
      _currentPly = 0;
      _previewingBestBefore = false;
      _loading = false;
    });
    _syncBoard(animate: false);
    if (widget.autoStartAnalysis && saved.isEmpty && moves.isNotEmpty) {
      await _runAnalysis(ref.read(settingsProvider).analysisMode);
    }
  }

  Position _displayedPosition() {
    if (_previewingBestBefore && _currentPly > 0 && _currentPly <= _moves.length) {
      return tryParseFen(_moves[_currentPly - 1].fenBefore) ?? Chess.initial;
    }
    return _positionAt(_currentPly);
  }

  Position _positionAt(int ply) {
    if (ply <= 0 || _moves.isEmpty) return Chess.initial;
    final idx = (ply - 1).clamp(0, _moves.length - 1);
    return tryParseFen(_moves[idx].fenAfter) ?? Chess.initial;
  }

  void _syncBoard({bool animate = true}) {
    final pos = _displayedPosition();
    final lastMove = (!_previewingBestBefore && _currentPly > 0 && _currentPly <= _moves.length)
        ? _moves[_currentPly - 1].move
        : null;
    final retrySide = _retryMode
        ? (pos.turn == Side.white ? PlayerSide.white : PlayerSide.black)
        : PlayerSide.none;
    _boardCtrl.updatePosition(
      GameData(
        fen: pos.fen,
        playerSide: retrySide,
        sideToMove: pos.turn,
        validMoves: _retryMode ? legalMovesFor(pos) : const {},
        lastMove: lastMove,
        kingSquareInCheck: pos.isCheck ? pos.board.kingOf(pos.turn) : null,
      ),
      animate: animate,
    );
  }

  void _goToPly(int ply, {bool animate = true}) {
    final clamped = ply.clamp(0, _moves.length);
    if (clamped == _currentPly && !_retryMode && !_previewingBestBefore) return;
    setState(() {
      _currentPly = clamped;
      _previewingBestBefore = false;
      _retryMode = false;
      _retryFeedback = null;
    });
    _syncBoard(animate: animate);
  }

  void _togglePreviewBest() {
    if (_currentPly <= 0 || _currentPly > _moves.length) return;
    final ev = _analysisByPly[_currentPly];
    if (ev?.bestUci == null) return;
    setState(() {
      _previewingBestBefore = !_previewingBestBefore;
      _retryMode = false;
      _retryFeedback = null;
    });
    _syncBoard(animate: false);
  }

  List<int> _errorPlies() {
    return _analysis
        .where((p) => p.classification.isCriticalError)
        .map((p) => p.ply)
        .toList()
      ..sort();
  }

  void _jumpToError({required bool next}) {
    final errs = _errorPlies();
    if (errs.isEmpty) return;
    if (next) {
      final target = errs.firstWhere((p) => p > _currentPly, orElse: () => errs.first);
      _goToPly(target, animate: false);
    } else {
      final target = errs.lastWhere((p) => p < _currentPly, orElse: () => errs.last);
      _goToPly(target, animate: false);
    }
  }

  Future<void> _runAnalysis(AnalysisMode mode) async {
    final game = _game;
    if (game == null || _moves.isEmpty || _analyzing) return;
    if (kExternalNnue) {
      final status = await ref.read(engineAssetManagerProvider).checkStatus();
      if (!status.isReady) {
        if (!mounted) return;
        setState(
          () => _analysisError =
              'Download Stockfish 18 neural weights in Settings (or Analyze → Bulk scan) before analyzing.',
        );
        return;
      }
    }
    final engine = ref.read(engineServiceProvider);
    final cancel = CancelToken();
    setState(() {
      _analyzing = true;
      _analysisError = null;
      _progressDone = 0;
      _progressTotal = _moves.length;
      _cancelToken = cancel;
    });

    try {
      await engine.configure(EngineConfig.forMode(mode));
      final runner = GameAnalysisRunner(engine);
      final res = await runner.analyzeGame(
        gameId: game.id,
        pgn: game.pgn ?? '',
        mode: mode,
        cancelToken: cancel,
        onProgress: (done, total, _) {
          if (!mounted) return;
          setState(() {
            _progressDone = done;
            _progressTotal = total;
          });
        },
      );
      await ref
          .read(gameRepositoryProvider)
          .saveGameAnalysis(res, playerColor: game.playerColor);
      await ref
          .read(progressRepositoryProvider)
          .logActivity(
            activityType: 'analysis',
            referenceId: game.id,
            durationSeconds: 180,
          );
      await syncAchievements(ref);
      final refreshed = await ref
          .read(gameRepositoryProvider)
          .getGameById(game.id);
      if (!mounted) return;
      setState(() {
        _game = refreshed ?? game;
        _analysis = res.plies;
        _analysisByPly = {for (final p in res.plies) p.ply: p};
        _analyzing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Stockfish ${mode.label} complete — Accuracy: ${(game.playerColor == 'white' ? res.whiteAccuracy : res.blackAccuracy).toStringAsFixed(1)}%.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _analyzing = false;
        _analysisError = (e is AppException && e.code == 'cancelled')
            ? null
            : e.toString();
      });
    } finally {
      _cancelToken = null;
    }
  }

  void _startRetryCurrentError() {
    if (_currentPly <= 0) return;
    final entry = _analysisByPly[_currentPly];
    if (entry == null || entry.bestUci == null) return;
    setState(() {
      _currentPly -= 1;
      _previewingBestBefore = false;
      _retryMode = true;
      _retryFeedback = 'Find a stronger move than ${entry.playedSan}!';
    });
    _syncBoard(animate: false);
  }

  void _onRetryMove(Move move, {bool? viaDragAndDrop}) {
    final targetPly = _currentPly + 1;
    final entry = _analysisByPly[targetPly];
    if (entry == null || !_retryMode) return;
    if (move.uci == entry.bestUci) {
      setState(() {
        _retryMode = false;
        _currentPly = targetPly;
        _retryFeedback =
            'Spot on! ${entry.bestSan ?? move.uci} is Stockfish’s top choice.';
      });
      _syncBoard();
    } else {
      setState(() {
        _retryFeedback =
            'Try again — ${entry.bestSan ?? entry.bestUci} was stronger than your guess.';
      });
    }
  }

  Future<void> _saveAsPersonalPuzzle() async {
    final game = _game;
    final entry = _analysisByPly[_currentPly];
    if (game == null ||
        entry == null ||
        entry.bestUci == null ||
        _currentPly <= 0) {
      return;
    }
    final fenBefore = _moves[_currentPly - 1].fenBefore;
    await ref
        .read(gameRepositoryProvider)
        .createPersonalPuzzle(
          game: game,
          fenBeforeMove: fenBefore,
          bestMoveUci: entry.bestUci!,
          ply: entry.ply,
          explanation:
              entry.explanation ?? 'From your game vs ${game.opponentName}.',
        );
    ref.read(dataVersionProvider.notifier).bump();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Saved to Personal Puzzles in Practice!')),
    );
  }

  Future<void> _showAnalysisModeSheet() async {
    final selected = await showModalBottomSheet<AnalysisMode>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Analyze with local Stockfish',
                style: ctx.textStyles.headlineSmall,
              ),
              const SizedBox(height: 3),
              Text(
                'Private on-device Stockfish 18. Higher depth uses more battery.',
                style: ctx.textStyles.bodySmall,
              ),
              const SizedBox(height: 12),
              DnaListGroup(
                children: AnalysisMode.values
                    .map(
                      (m) => InkWell(
                        onTap: () => Navigator.of(ctx).pop(m),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${m.label} · Depth ${m.depth}',
                                      style: ctx.textStyles.titleMedium,
                                    ),
                                    Text(
                                      m.description,
                                      style: ctx.textStyles.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right_rounded),
                            ],
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        ),
      ),
    );
    if (selected != null) {
      await ref
          .read(settingsProvider.notifier)
          .patch((s) => s.copyWith(analysisMode: selected));
      await _runAnalysis(selected);
    }
  }

  /// Legality-guaranteed arrow builder: NEVER draws a stale move onto the wrong FEN.
  Set<Shape> _buildVerifiedArrows(ChessDnaPalette dna, Position displayedPos) {
    if (!_showBestArrow || _retryMode) return const {};
    final shapes = <Shape>{};
    if (_previewingBestBefore && _currentPly > 0) {
      final ev = _analysisByPly[_currentPly];
      final bestUci = ev?.bestUci;
      if (bestUci != null) {
        final m = parseLegalUci(displayedPos, bestUci);
        if (m is NormalMove) {
          shapes.add(
            Arrow(
              color: dna.primary.withValues(alpha: 0.85),
              orig: m.from,
              dest: m.to,
            ),
          );
        }
      }
      return shapes;
    }

    // When displaying posAfter ply k, the ONLY legal best-move arrow for the
    // side now to move is ply k+1's bestUci (evaluated from posAfter!).
    final nextEv = _analysisByPly[_currentPly + 1];
    final nextBest = nextEv?.bestUci;
    if (nextBest != null && _analysis.isNotEmpty) {
      final m = parseLegalUci(displayedPos, nextBest);
      if (m is NormalMove) {
        shapes.add(
          Arrow(
            color: dna.primary.withValues(alpha: 0.52),
            orig: m.from,
            dest: m.to,
          ),
        );
      }
    }
    return shapes;
  }

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    final settings = ref.watch(settingsProvider);

    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Game review')),
        body: const DnaLoadingBlock(label: 'Loading game…'),
      );
    }
    final game = _game;
    if (game == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Game review')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: DnaErrorState(
              message: 'This game could not be found in local storage.',
            ),
          ),
        ),
      );
    }

    final displayedPos = _displayedPosition();
    final matWhite = materialBalanceWhite(displayedPos);
    final currentEval = _previewingBestBefore
        ? _analysisByPly[_currentPly - 1]
        : _analysisByPly[_currentPly];
    final plyEval = _currentPly > 0 ? _analysisByPly[_currentPly] : null;
    final hasEvalHere = currentEval != null;
    final cmWinner = checkmateWinnerIsWhite(displayedPos.fen);

    final evalFrac = (hasEvalHere || cmWinner != null)
        ? EvalMath.evalBarFraction(
            cp: currentEval?.evalCp,
            mate: currentEval?.evalMate,
            checkmateWhiteWins: cmWinner,
          )
        : 0.5;
    final evalLabel = EvalMath.formatScore(
      cp: currentEval?.evalCp,
      mate: currentEval?.evalMate,
      isAvailable: hasEvalHere,
      checkmateWhiteWins: cmWinner,
    );

    final shapes = _buildVerifiedArrows(dna, displayedPos);
    final errPlies = _errorPlies();

    // Determine top/bottom players matching board orientation
    final topIsWhite = _orientation == Side.black;
    final topName = topIsWhite ? game.whiteName : game.blackName;
    final topRating = topIsWhite ? game.whiteRating : game.blackRating;
    final topMat = topIsWhite ? matWhite : -matWhite;
    final bottomName = topIsWhite ? game.blackName : game.whiteName;
    final bottomRating = topIsWhite ? game.blackRating : game.whiteRating;
    final bottomMat = topIsWhite ? -matWhite : matWhite;

    // Move quality summary counts for analyzed games
    int countClass(MoveClassification c) =>
        _analysis.where((p) => p.classification == c).length;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'vs ${game.opponentName}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: 'Flip board',
            icon: const Icon(Icons.swap_vert_rounded),
            onPressed: () => setState(
              () => _orientation = _orientation == Side.white
                  ? Side.black
                  : Side.white,
            ),
          ),
          PopupMenuButton<String>(
            onSelected: (value) async {
              final pos = _displayedPosition();
              if (value == 'copy_fen') {
                await Clipboard.setData(ClipboardData(text: pos.fen));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('FEN copied to clipboard.')),
                );
              } else if (value == 'share_pgn') {
                await SharePlus.instance.share(
                  ShareParams(
                    text: game.pgn ?? pos.fen,
                    subject: 'Chess DNA Game vs ${game.opponentName}',
                  ),
                );
              } else if (value == 'toggle_arrows') {
                setState(() => _showBestArrow = !_showBestArrow);
              } else if (value == 'analyze') {
                await _showAnalysisModeSheet();
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'analyze',
                child: Text('Run / re-run Stockfish'),
              ),
              PopupMenuItem(
                value: 'toggle_arrows',
                child: Text(
                  _showBestArrow ? 'Hide arrows' : 'Show best-move arrows',
                ),
              ),
              const PopupMenuItem(
                value: 'copy_fen',
                child: Text('Copy current FEN'),
              ),
              const PopupMenuItem(
                value: 'share_pgn',
                child: Text('Export / share PGN'),
              ),
            ],
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          const evalBarW = 22.0;
          final boardSize = (constraints.maxWidth - 20 - evalBarW - 6).clamp(
            236.0,
            436.0,
          );

          final whiteBarAtBottom = _orientation == Side.white;
          final labelInWhite = evalFrac >= 0.5;
          final pinTop = whiteBarAtBottom ? !labelInWhite : labelInWhite;

          return ListView(
            padding: const EdgeInsets.fromLTRB(10, 2, 10, 24),
            children: [
              // Opening + Accuracy strip
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  children: [
                    if (game.eco != null && game.eco!.isNotEmpty) ...[
                      DnaTag(label: game.eco!),
                      const SizedBox(width: 6),
                    ],
                    Expanded(
                      child: Text(
                        game.openingName,
                        style: context.textStyles.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (game.isAnalyzed)
                      DnaTag(
                        label:
                            'Acc ${game.playerAccuracy?.toStringAsFixed(1) ?? '—'}%',
                        color: dna.primary,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),

              if (_analyzing) ...[
                DnaSurface(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Analyzing move $_progressDone of $_progressTotal…',
                              style: context.textStyles.labelMedium,
                            ),
                            const SizedBox(height: 3),
                            LinearProgressIndicator(
                              value: _progressTotal > 0
                                  ? _progressDone / _progressTotal
                                  : null,
                              minHeight: 4,
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => _cancelToken?.cancel(),
                        child: const Text('Stop'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
              ] else if (_analysisError != null) ...[
                DnaErrorState(
                  title: 'Engine analysis stopped',
                  message: _analysisError!,
                  onRetry: _showAnalysisModeSheet,
                ),
                const SizedBox(height: 6),
              ],

              // Top Player Bar
              _PlayerBar(
                name: topName,
                rating: topRating,
                isWhite: topIsWhite,
                materialAdv: topMat,
              ),
              const SizedBox(height: 4),

              // Properly oriented Eval Bar + Chessboard
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: evalBarW,
                    height: boardSize,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: Stack(
                        children: [
                          Container(color: const Color(0xFF232926)),
                          Align(
                            alignment: whiteBarAtBottom
                                ? Alignment.bottomCenter
                                : Alignment.topCenter,
                            child: AnimatedFractionallySizedBox(
                              duration: const Duration(milliseconds: 200),
                              heightFactor: evalFrac,
                              widthFactor: 1,
                              child: Container(color: const Color(0xFFF2EFE7)),
                            ),
                          ),
                          Positioned(
                            left: 0,
                            right: 0,
                            top: evalLabel == '—'
                                ? 0
                                : (pinTop ? 4 : null),
                            bottom: evalLabel == '—'
                                ? 0
                                : (pinTop ? null : 4),
                            child: evalLabel == '—'
                                ? Center(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 2,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xD91E2421),
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                      child: const Text(
                                        '—',
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFFF4F1EA),
                                        ),
                                      ),
                                    ),
                                  )
                                : RotatedBox(
                                    quarterTurns: 3,
                                    child: Text(
                                      evalLabel,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontFamily: ChessDnaTheme.monoFont,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        color: labelInWhite
                                            ? const Color(0xFF1A201D)
                                            : const Color(0xFFF4F1EA),
                                      ),
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Chessboard(
                      size: boardSize,
                      controller: _boardCtrl,
                      orientation: _orientation,
                      onMove: _retryMode ? _onRetryMove : null,
                      shapes: shapes,
                      settings: ChessboardSettings(
                        colorScheme: settings.boardTheme.colorScheme,
                        pieceAssets: pieceSetFromName(settings.pieceSetName)
                            .assets,
                        animationDuration: const Duration(milliseconds: 160),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),

              // Bottom Player Bar
              _PlayerBar(
                name: bottomName,
                rating: bottomRating,
                isWhite: !topIsWhite,
                materialAdv: bottomMat,
              ),

              const SizedBox(height: 6),

              // Compact Navigation & Error Stepper
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    tooltip: 'Start',
                    onPressed: _currentPly > 0
                        ? () => _goToPly(0, animate: false)
                        : null,
                    icon: const Icon(Icons.first_page_rounded, size: 22),
                  ),
                  IconButton(
                    tooltip: 'Previous move',
                    onPressed: _currentPly > 0
                        ? () => _goToPly(_currentPly - 1)
                        : null,
                    icon: const Icon(Icons.chevron_left_rounded, size: 26),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: dna.surfaceMuted,
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(
                      _previewingBestBefore
                          ? 'Alt: ${plyEval?.bestSan ?? ''}'
                          : (_currentPly == 0
                                ? 'Start'
                                : '${((_currentPly + 1) ~/ 2)}.${_currentPly.isOdd ? '' : '..'} ${_moves[_currentPly - 1].san}'),
                      style: ChessDnaTheme.mono(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: dna.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next move',
                    onPressed: _currentPly < _moves.length
                        ? () => _goToPly(_currentPly + 1)
                        : null,
                    icon: const Icon(Icons.chevron_right_rounded, size: 26),
                  ),
                  IconButton(
                    tooltip: 'End',
                    onPressed: _currentPly < _moves.length
                        ? () => _goToPly(_moves.length, animate: false)
                        : null,
                    icon: const Icon(Icons.last_page_rounded, size: 22),
                  ),
                ],
              ),

              if (errPlies.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Row(
                    children: [
                      TextButton.icon(
                        onPressed: () => _jumpToError(next: false),
                        icon: const Icon(Icons.skip_previous_rounded, size: 17),
                        label: const Text('Prev error'),
                      ),
                      const Spacer(),
                      Text(
                        '${errPlies.length} critical',
                        style: context.textStyles.bodySmall?.copyWith(
                          color: dna.mistake,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () => _jumpToError(next: true),
                        icon: const Icon(Icons.skip_next_rounded, size: 17),
                        label: const Text('Next error'),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 4),

              // Eval graph OR primary Run Analysis button
              if (_analysis.isNotEmpty) ...[
                EvalGraph(
                  plies: _analysis,
                  selectedPly: _currentPly,
                  onSelectPly: (p) => _goToPly(p, animate: false),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    DnaTag(
                      label: '${countClass(MoveClassification.best)} Best',
                      color: dna.win,
                      backgroundColor: dna.win.withValues(alpha: 0.12),
                    ),
                    DnaTag(
                      label:
                          '${countClass(MoveClassification.inaccuracy)} Inacc.',
                      color: dna.inaccuracy,
                      backgroundColor: dna.inaccuracy.withValues(alpha: 0.12),
                    ),
                    DnaTag(
                      label: '${countClass(MoveClassification.mistake)} Mist.',
                      color: dna.mistake,
                      backgroundColor: dna.mistake.withValues(alpha: 0.12),
                    ),
                    DnaTag(
                      label: '${countClass(MoveClassification.blunder)} Blund.',
                      color: dna.blunder,
                      backgroundColor: dna.blunder.withValues(alpha: 0.12),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ] else if (!_analyzing && _moves.isNotEmpty) ...[
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _showAnalysisModeSheet,
                    icon: const Icon(Icons.memory_rounded, size: 18),
                    label: const Text('Analyze with local Stockfish'),
                  ),
                ),
                const SizedBox(height: 8),
              ],

              // Explanation / Retry / Alternative preview card
              if (_retryFeedback != null)
                DnaSurface(
                  color: dna.primarySoft,
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    _retryFeedback!,
                    style: context.textStyles.bodyMedium?.copyWith(
                      color: dna.ink,
                    ),
                  ),
                )
              else if (plyEval != null)
                DnaSurface(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          DnaTag(
                            label:
                                '${plyEval.classification.label} · ${plyEval.phase.label}',
                            color: _colorFor(dna, plyEval.classification),
                            backgroundColor: _colorFor(
                              dna,
                              plyEval.classification,
                            ).withValues(alpha: 0.14),
                          ),
                          const Spacer(),
                          Text(
                            'd${plyEval.depth} · $evalLabel',
                            style: ChessDnaTheme.mono(
                              fontSize: 11.5,
                              color: dna.inkMuted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _previewingBestBefore
                            ? 'Showing position BEFORE move ${(plyEval.ply + 1) ~/ 2}. Green arrow shows Stockfish’s alternative: ${plyEval.bestSan ?? plyEval.bestUci}.'
                            : (plyEval.explanation ??
                                  plyEval.classification.shortHelp),
                        style: context.textStyles.bodyMedium?.copyWith(
                          color: dna.ink,
                        ),
                      ),
                      if (plyEval.bestUci != null &&
                          plyEval.bestUci != plyEval.playedUci) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _togglePreviewBest,
                              icon: Icon(
                                _previewingBestBefore
                                    ? Icons.undo_rounded
                                    : Icons.lightbulb_outline_rounded,
                                size: 16,
                              ),
                              label: Text(
                                _previewingBestBefore
                                    ? 'Back to played'
                                    : 'Show ${plyEval.bestSan ?? 'better move'}',
                              ),
                            ),
                            if (plyEval.classification.isError) ...[
                              OutlinedButton.icon(
                                onPressed: _startRetryCurrentError,
                                icon: const Icon(Icons.replay_rounded, size: 16),
                                label: const Text('Retry'),
                              ),
                              TextButton.icon(
                                onPressed: _saveAsPersonalPuzzle,
                                icon: const Icon(
                                  Icons.bookmark_add_outlined,
                                  size: 16,
                                ),
                                label: const Text('Save puzzle'),
                              ),
                            ],
                          ],
                        ),
                      ],
                      if (plyEval.pvUci != null &&
                          plyEval.pvUci!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        InkWell(
                          onTap: () => setState(
                            () => _showEngineDetails = !_showEngineDetails,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                Text(
                                  _showEngineDetails
                                      ? 'Hide Stockfish line'
                                      : 'Show Stockfish line',
                                  style: context.textStyles.labelMedium?.copyWith(
                                    color: dna.primary,
                                  ),
                                ),
                                Icon(
                                  _showEngineDetails
                                      ? Icons.expand_less_rounded
                                      : Icons.expand_more_rounded,
                                  size: 16,
                                  color: dna.primary,
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_showEngineDetails && _currentPly > 0)
                          Text(
                            formatPvAsSan(
                              _moves[_currentPly - 1].fenBefore,
                              plyEval.pvUci!,
                              maxMoves: 6,
                            ),
                            style: ChessDnaTheme.mono(
                              fontSize: 11.5,
                              color: dna.inkSecondary,
                            ),
                          ),
                      ],
                    ],
                  ),
                ),

              const SizedBox(height: 10),

              // Clean paired move table (`1. e4  e5`)
              DnaSurface(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                child: Column(
                  children: List.generate((_moves.length + 1) ~/ 2, (rowIdx) {
                    final wIdx = rowIdx * 2;
                    final bIdx = wIdx + 1;
                    final wMove = _moves[wIdx];
                    final bMove = bIdx < _moves.length ? _moves[bIdx] : null;
                    final wEv = _analysisByPly[wMove.ply];
                    final bEv = bMove != null ? _analysisByPly[bMove.ply] : null;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 1),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 28,
                            child: Text(
                              '${rowIdx + 1}.',
                              style: ChessDnaTheme.mono(
                                fontSize: 11.5,
                                color: dna.inkMuted,
                              ),
                            ),
                          ),
                          Expanded(
                            child: _MoveCell(
                              san: '${wMove.san}${wEv?.classification.symbol ?? ''}',
                              active: _currentPly == wMove.ply,
                              accentColor:
                                  wEv != null && wEv.classification.isError
                                  ? _colorFor(dna, wEv.classification)
                                  : null,
                              onTap: () => _goToPly(wMove.ply),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: bMove == null
                                ? const SizedBox.shrink()
                                : _MoveCell(
                                    san: '${bMove.san}${bEv?.classification.symbol ?? ''}',
                                    active: _currentPly == bMove.ply,
                                    accentColor:
                                        bEv != null &&
                                            bEv.classification.isError
                                        ? _colorFor(dna, bEv.classification)
                                        : null,
                                    onTap: () => _goToPly(bMove.ply),
                                  ),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Color _colorFor(ChessDnaPalette dna, MoveClassification c) => switch (c) {
    MoveClassification.best => dna.win,
    MoveClassification.excellent => dna.brilliant,
    MoveClassification.inaccuracy => dna.inaccuracy,
    MoveClassification.mistake => dna.mistake,
    MoveClassification.blunder || MoveClassification.missedWin => dna.blunder,
    _ => dna.inkSecondary,
  };
}

class _PlayerBar extends StatelessWidget {
  const _PlayerBar({
    required this.name,
    required this.rating,
    required this.isWhite,
    required this.materialAdv,
  });

  final String name;
  final int? rating;
  final bool isWhite;
  final int materialAdv;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Row(
        children: [
          Container(
            width: 17,
            height: 17,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              color: isWhite
                  ? const Color(0xFFF6F3EC)
                  : const Color(0xFF1E2421),
              border: Border.all(
                color: isWhite
                    ? const Color(0xFF8C948E)
                    : const Color(0xFF6B756F),
                width: 1,
              ),
            ),
            child: Text(
              isWhite ? 'W' : 'B',
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                color: isWhite
                    ? const Color(0xFF1A201D)
                    : const Color(0xFFF5F3EE),
              ),
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              '$name${rating != null ? ' ($rating)' : ''}',
              style: context.textStyles.titleMedium?.copyWith(fontSize: 13),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (materialAdv > 0)
            Text(
              '+$materialAdv',
              style: ChessDnaTheme.mono(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: dna.inkSecondary,
              ),
            ),
        ],
      ),
    );
  }
}

class _MoveCell extends StatelessWidget {
  const _MoveCell({
    required this.san,
    required this.active,
    required this.onTap,
    this.accentColor,
  });

  final String san;
  final bool active;
  final VoidCallback onTap;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(5),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: active ? dna.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(5),
        ),
        child: Text(
          san,
          style: ChessDnaTheme.mono(
            fontSize: 12.5,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? dna.onPrimary : (accentColor ?? dna.ink),
          ),
        ),
      ),
    );
  }
}
