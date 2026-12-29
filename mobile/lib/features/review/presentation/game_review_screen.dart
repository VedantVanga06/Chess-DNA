import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/chess/chess_utils.dart';
import '../../../core/chess/eval_math.dart';
import '../../../core/engine/engine_models.dart';
import '../../../core/engine/game_analysis_runner.dart';
import '../../../core/models/domain_models.dart';
import '../../../core/network/api_client.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/board_themes.dart';
import '../../../core/theme/chess_dna_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import 'eval_graph.dart';

/// Interactive Game Review screen with `chessground` board, eval bar, eval graph,
/// best-move arrows, retry mode, PGN/FEN export, personal puzzle creation, and Stockfish control.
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
  int _currentPly = 0; // 0 = initial position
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
      _loading = false;
    });
    _syncBoard(animate: false);
    if (widget.autoStartAnalysis && saved.isEmpty && moves.isNotEmpty) {
      await _runAnalysis(ref.read(settingsProvider).analysisMode);
    }
  }

  Position _positionAt(int ply) {
    if (ply <= 0 || _moves.isEmpty) return Chess.initial;
    final idx = (ply - 1).clamp(0, _moves.length - 1);
    return tryParseFen(_moves[idx].fenAfter) ?? Chess.initial;
  }

  void _syncBoard({bool animate = true}) {
    final pos = _positionAt(_currentPly);
    final lastMove = _currentPly > 0 && _currentPly <= _moves.length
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
    if (clamped == _currentPly && !_retryMode) return;
    setState(() {
      _currentPly = clamped;
      _retryMode = false;
      _retryFeedback = null;
    });
    _syncBoard(animate: animate);
  }

  Future<void> _runAnalysis(AnalysisMode mode) async {
    final game = _game;
    if (game == null || _moves.isEmpty || _analyzing) return;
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
      final runner = GameAnalysisRunner(engine);
      final res = await runner.analyzeGame(
        gameId: game.id,
        pgn: game.pgn ?? '',
        mode: mode,
        cancelToken: cancel,
        onProgress: (done, total, ply) {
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
        if (e is AppException && e.code == 'cancelled') {
          _analysisError = null;
        } else {
          _analysisError = e.toString();
        }
      });
    } finally {
      _cancelToken = null;
    }
  }

  void _startRetryCurrentError() {
    if (_currentPly <= 0) return;
    final entry = _analysisByPly[_currentPly];
    if (entry == null || entry.bestUci == null) return;
    // Step back to position right before the mistake
    setState(() {
      _currentPly -= 1;
      _retryMode = true;
      _retryFeedback = 'Find a stronger move than ${entry.playedSan}!';
    });
    _syncBoard(animate: false);
  }

  void _onRetryMove(Move move, {bool? viaDragAndDrop}) {
    final targetPly = _currentPly + 1;
    final entry = _analysisByPly[targetPly];
    if (entry == null || !_retryMode) return;
    final played = move.uci;
    if (played == entry.bestUci) {
      setState(() {
        _retryMode = false;
        _retryFeedback =
            'Spot on! ${entry.bestSan ?? played} is Stockfish’s top move.';
      });
      _syncBoard();
    } else {
      setState(() {
        _retryFeedback =
            'Not quite — ${entry.bestSan ?? entry.bestUci} was stronger. Try again or step forward.';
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
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Run local Stockfish analysis',
                style: ctx.textStyles.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                'Runs privately on your device using Stockfish 18. Higher depth uses more battery.',
                style: ctx.textStyles.bodySmall,
              ),
              const SizedBox(height: 14),
              ...AnalysisMode.values.map(
                (m) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: DnaSurface(
                    padding: const EdgeInsets.all(14),
                    onTap: () => Navigator.of(ctx).pop(m),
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

    final currentEval = _analysisByPly[_currentPly];
    final evalFrac = EvalMath.evalBarFraction(
      cp: currentEval?.evalCp,
      mate: currentEval?.evalMate,
    );
    final evalLabel = EvalMath.formatScore(
      cp: currentEval?.evalCp,
      mate: currentEval?.evalMate,
    );

    // Best move arrow overlay on error/retry positions
    final shapes = <Shape>{};
    if (_showBestArrow &&
        !_retryMode &&
        currentEval?.bestUci != null &&
        _currentPly > 0) {
      final best = Move.parse(currentEval!.bestUci!);
      if (best is NormalMove) {
        shapes.add(
          Arrow(
            color: dna.primary.withValues(alpha: 0.78),
            orig: best.from,
            dest: best.to,
          ),
        );
      }
    }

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
              final pos = _positionAt(_currentPly);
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
                child: Text('Re-run Stockfish analysis'),
              ),
              PopupMenuItem(
                value: 'toggle_arrows',
                child: Text(
                  _showBestArrow
                      ? 'Hide best-move arrows'
                      : 'Show best-move arrows',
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
          const evalBarW = 20.0;
          final boardSize = (constraints.maxWidth - 24 - evalBarW - 6).clamp(
            240.0,
            440.0,
          );

          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 28),
            children: [
              // Opening + Accuracy header bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  children: [
                    if (game.eco != null && game.eco!.isNotEmpty) ...[
                      DnaTag(label: game.eco!),
                      const SizedBox(width: 8),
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
              const SizedBox(height: 8),

              // Analysis progress or CTA banner
              if (_analyzing) ...[
                DnaSurface(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 18,
                        height: 18,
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
                            const SizedBox(height: 4),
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
                const SizedBox(height: 8),
              ] else if (_analysisError != null) ...[
                DnaErrorState(
                  title: 'Engine analysis stopped',
                  message: _analysisError!,
                  onRetry: _showAnalysisModeSheet,
                ),
                const SizedBox(height: 8),
              ],

              // Board + Eval Bar
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: evalBarW,
                    height: boardSize,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: Stack(
                        children: [
                          Container(color: const Color(0xFF282E2B)),
                          Align(
                            alignment: _orientation == Side.white
                                ? Alignment.bottomCenter
                                : Alignment.topCenter,
                            child: AnimatedFractionallySizedBox(
                              duration: const Duration(milliseconds: 220),
                              heightFactor: evalFrac,
                              widthFactor: 1,
                              child: Container(color: const Color(0xFFF3EFE6)),
                            ),
                          ),
                          Positioned(
                            left: 0,
                            right: 0,
                            top: evalFrac > 0.5 ? null : 4,
                            bottom: evalFrac > 0.5 ? 4 : null,
                            child: RotatedBox(
                              quarterTurns: 3,
                              child: Text(
                                evalLabel,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: evalFrac > 0.5
                                      ? const Color(0xFF1F2421)
                                      : const Color(0xFFF6F3EC),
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
                    borderRadius: BorderRadius.circular(10),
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

              const SizedBox(height: 10),

              // Move navigation bar
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton(
                    tooltip: 'Start',
                    onPressed: _currentPly > 0
                        ? () => _goToPly(0, animate: false)
                        : null,
                    icon: const Icon(Icons.first_page_rounded),
                  ),
                  IconButton(
                    tooltip: 'Previous move',
                    onPressed: _currentPly > 0
                        ? () => _goToPly(_currentPly - 1)
                        : null,
                    icon: const Icon(Icons.chevron_left_rounded, size: 28),
                  ),
                  Text(
                    _currentPly == 0
                        ? 'Start'
                        : '${((_currentPly + 1) ~/ 2)}.${_currentPly.isOdd ? '' : '..'} ${_moves[_currentPly - 1].san}',
                    style: ChessDnaTheme.mono(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: dna.ink,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next move',
                    onPressed: _currentPly < _moves.length
                        ? () => _goToPly(_currentPly + 1)
                        : null,
                    icon: const Icon(Icons.chevron_right_rounded, size: 28),
                  ),
                  IconButton(
                    tooltip: 'End',
                    onPressed: _currentPly < _moves.length
                        ? () => _goToPly(_moves.length, animate: false)
                        : null,
                    icon: const Icon(Icons.last_page_rounded),
                  ),
                ],
              ),

              const SizedBox(height: 8),

              // Evaluation graph or primary Run Analysis CTA
              if (_analysis.isNotEmpty) ...[
                EvalGraph(
                  plies: _analysis,
                  selectedPly: _currentPly,
                  onSelectPly: (p) => _goToPly(p, animate: false),
                ),
                const SizedBox(height: 10),
              ] else if (!_analyzing && _moves.isNotEmpty) ...[
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _showAnalysisModeSheet,
                    icon: const Icon(Icons.memory_rounded, size: 19),
                    label: const Text('Analyze with local Stockfish'),
                  ),
                ),
                const SizedBox(height: 10),
              ],

              // Contextual move explanation panel
              if (_retryFeedback != null)
                DnaSurface(
                  color: dna.primarySoft,
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Icon(
                        Icons.track_changes_rounded,
                        size: 20,
                        color: dna.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _retryFeedback!,
                          style: context.textStyles.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                )
              else if (currentEval != null)
                DnaSurface(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          DnaTag(
                            label:
                                '${currentEval.classification.label} (${currentEval.phase.label})',
                            color: _colorFor(dna, currentEval.classification),
                            backgroundColor: _colorFor(
                              dna,
                              currentEval.classification,
                            ).withValues(alpha: 0.14),
                          ),
                          const Spacer(),
                          Text(
                            'd${currentEval.depth} · $evalLabel',
                            style: ChessDnaTheme.mono(
                              fontSize: 12,
                              color: dna.inkMuted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        currentEval.explanation ??
                            currentEval.classification.shortHelp,
                        style: context.textStyles.bodyMedium?.copyWith(
                          color: dna.ink,
                        ),
                      ),
                      if (currentEval.classification.isError &&
                          currentEval.bestUci != null) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _startRetryCurrentError,
                              icon: const Icon(Icons.replay_rounded, size: 17),
                              label: const Text('Retry position'),
                            ),
                            TextButton.icon(
                              onPressed: _saveAsPersonalPuzzle,
                              icon: const Icon(
                                Icons.bookmark_add_outlined,
                                size: 17,
                              ),
                              label: const Text('Save as puzzle'),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),

              const SizedBox(height: 12),

              // Compact horizontal SAN move strip
              DnaSurface(
                padding: const EdgeInsets.all(12),
                child: Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: List.generate(_moves.length, (idx) {
                    final ply = idx + 1;
                    final m = _moves[idx];
                    final ev = _analysisByPly[ply];
                    final isCurrent = ply == _currentPly;
                    final badgeColor = ev != null && ev.classification.isError
                        ? _colorFor(dna, ev.classification)
                        : dna.ink;
                    return InkWell(
                      onTap: () => _goToPly(ply),
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isCurrent ? dna.primary : Colors.transparent,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${ply.isOdd ? '${(ply + 1) ~/ 2}. ' : ''}${m.san}${ev?.classification.symbol ?? ''}',
                          style: ChessDnaTheme.mono(
                            fontSize: 12.5,
                            fontWeight: isCurrent
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isCurrent ? dna.onPrimary : badgeColor,
                          ),
                        ),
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

  static Color _colorFor(ChessDnaPalette dna, MoveClassification c) =>
      switch (c) {
        MoveClassification.book => dna.inkMuted,
        MoveClassification.best => dna.win,
        MoveClassification.excellent => dna.win,
        MoveClassification.good => dna.primary,
        MoveClassification.inaccuracy => dna.inaccuracy,
        MoveClassification.mistake => dna.mistake,
        MoveClassification.blunder => dna.blunder,
        MoveClassification.missedWin => dna.blunder,
      };
}
