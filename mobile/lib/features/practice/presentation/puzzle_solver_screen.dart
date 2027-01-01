import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/chess/chess_utils.dart';
import '../../../core/models/domain_models.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/board_themes.dart';
import '../../../core/theme/chess_dna_theme.dart';
import '../../../core/widgets/common_widgets.dart';

enum _SolveState { loading, playing, wrong, solved, replaying, empty }

/// Interactive tactical puzzle solver V0.2 with provisional calibration,
/// session tally & summary modal, tap/drag moves, legal highlights, hints, and replay.
class PuzzleSolverScreen extends ConsumerStatefulWidget {
  const PuzzleSolverScreen({
    super.key,
    this.mode = 'adaptive',
    this.theme,
    this.difficulty,
  });

  final String mode;
  final String? theme;
  final String? difficulty;

  @override
  ConsumerState<PuzzleSolverScreen> createState() => _PuzzleSolverScreenState();
}

class _PuzzleSolverScreenState extends ConsumerState<PuzzleSolverScreen> {
  List<PuzzleRecord> _queue = const [];
  int _queueIndex = 0;
  PuzzleRecord? _puzzle;
  Position _position = Chess.initial;
  Side _orientation = Side.white;
  Move? _lastMove;
  int _solutionIdx = 0;
  int _hintLevel = 0;
  bool _usedHint = false;
  bool _failedOnce = false;
  _SolveState _state = _SolveState.loading;
  String _feedback = '';
  int? _ratingDelta;
  int _sessionSolved = 0;
  int _sessionAttempted = 0;
  int _sessionStartRating = 1200;
  DateTime _startedAt = DateTime.now();
  late ChessboardController _boardCtrl;

  @override
  void initState() {
    super.initState();
    _sessionStartRating = ref.read(settingsProvider).puzzleRating;
    _boardCtrl = ChessboardController(
      game: GameData(
        fen: Chess.initial.fen,
        playerSide: PlayerSide.none,
        sideToMove: Side.white,
        validMoves: const {},
      ),
    );
    _loadQueue();
  }

  @override
  void dispose() {
    _boardCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadQueue() async {
    setState(() => _state = _SolveState.loading);
    final repo = ref.read(puzzleRepositoryProvider);
    final rating = ref.read(settingsProvider).puzzleRating;
    List<PuzzleRecord> list = [];

    if (widget.mode == 'personalized_daily') {
      final pStats = await repo.getStats();
      final weakThemes = pStats.themeAccuracy.entries.toList()
        ..sort((a, b) => a.value.compareTo(b.value));
      final weakKeys = weakThemes
          .where((e) => e.value < 75)
          .map((e) => e.key)
          .toList();
      final pick = await repo.getPersonalizedDailyPuzzle(
        targetRating: rating,
        weakThemes: weakKeys,
      );
      if (pick != null) list.add(pick);
      final extras = await repo.getPuzzles(targetRating: rating, limit: 15);
      for (final ex in extras) {
        if (pick == null || ex.id != pick.id) list.add(ex);
      }
    } else if (widget.mode == 'daily') {
      final daily = await repo.getDailyPuzzle(allowNetwork: true);
      if (daily != null) list.add(daily);
      list.addAll(await repo.getPuzzles(targetRating: rating, limit: 15));
    } else if (widget.mode == 'review') {
      list = await repo.getPuzzles(dueForReviewOnly: true, limit: 25);
    } else if (widget.mode == 'personal') {
      list = await repo.getPuzzles(source: 'personal', limit: 30);
    } else {
      list = await repo.getPuzzles(
        theme: widget.theme,
        difficulty: widget.difficulty,
        targetRating: rating,
        limit: 30,
      );
    }

    if (!mounted) return;
    if (list.isEmpty) {
      setState(() {
        _queue = const [];
        _puzzle = null;
        _state = _SolveState.empty;
      });
      return;
    }
    _queue = list;
    _queueIndex = 0;
    _startPuzzle(list.first);
  }

  void _startPuzzle(PuzzleRecord p) {
    Position pos = tryParseFen(p.fen) ?? Chess.initial;
    Move? setupMove;
    if (p.setupMoveUci != null) {
      setupMove = parseLegalUci(pos, p.setupMoveUci!);
      if (setupMove != null) pos = pos.play(setupMove);
    }
    setState(() {
      _puzzle = p;
      _position = pos;
      _orientation = pos.turn;
      _lastMove = setupMove;
      _solutionIdx = 0;
      _hintLevel = 0;
      _usedHint = false;
      _failedOnce = false;
      _ratingDelta = null;
      _state = _SolveState.playing;
      _startedAt = DateTime.now();
      _feedback =
          '${pos.turn == Side.white ? 'White' : 'Black'} to move — find the best move.';
    });
    _syncBoard(animate: false);
  }

  void _syncBoard({bool animate = true}) {
    final allowPlay =
        _state == _SolveState.playing || _state == _SolveState.wrong;
    final playerSide = allowPlay
        ? (_orientation == Side.white ? PlayerSide.white : PlayerSide.black)
        : PlayerSide.none;
    _boardCtrl.updatePosition(
      GameData(
        fen: _position.fen,
        playerSide: playerSide,
        sideToMove: _position.turn,
        validMoves: allowPlay ? legalMovesFor(_position) : const {},
        lastMove: _lastMove,
        kingSquareInCheck: _position.isCheck
            ? _position.board.kingOf(_position.turn)
            : null,
      ),
      animate: animate,
    );
  }

  Future<void> _onMove(Move move, {bool? viaDragAndDrop}) async {
    final p = _puzzle;
    if (p == null ||
        (_state != _SolveState.playing && _state != _SolveState.wrong)) {
      return;
    }
    if (_solutionIdx >= p.solutionUci.length) return;

    final expectedUci = p.solutionUci[_solutionIdx];
    final afterMove = _position.play(move);
    final isMateOverride =
        afterMove.isCheckmate && _solutionIdx == p.solutionUci.length - 1;

    if (move.uci == expectedUci || isMateOverride) {
      if (ref.read(settingsProvider).hapticsEnabled) {
        await HapticFeedback.selectionClick();
      }
      setState(() {
        _position = afterMove;
        _lastMove = move;
        _solutionIdx += 1;
        _hintLevel = 0;
        _state = _SolveState.playing;
      });
      _syncBoard();

      if (_solutionIdx >= p.solutionUci.length || afterMove.isCheckmate) {
        await _completePuzzle(solved: !_failedOnce);
      } else {
        setState(() => _feedback = 'Strong move! Keep calculating…');
        await Future<void>.delayed(const Duration(milliseconds: 340));
        if (!mounted || _puzzle?.id != p.id) return;
        final replyUci = p.solutionUci[_solutionIdx];
        final replyMove = parseLegalUci(_position, replyUci);
        if (replyMove != null) {
          setState(() {
            _position = _position.play(replyMove);
            _lastMove = replyMove;
            _solutionIdx += 1;
            _feedback = 'Opponent replied — find the follow-up.';
          });
          _syncBoard();
          if (_solutionIdx >= p.solutionUci.length) {
            await _completePuzzle(solved: !_failedOnce);
          }
        }
      }
    } else {
      if (ref.read(settingsProvider).hapticsEnabled) {
        await HapticFeedback.mediumImpact();
      }
      setState(() {
        _failedOnce = true;
        _state = _SolveState.wrong;
        _feedback = 'Not the strongest move — check threats or tap Hint.';
      });
      _syncBoard(animate: false);
    }
  }

  Future<void> _completePuzzle({required bool solved}) async {
    final p = _puzzle!;
    final elapsedMs = DateTime.now().difference(_startedAt).inMilliseconds;
    final currentRating = ref.read(settingsProvider).puzzleRating;
    final totalPrior = (ref.read(puzzleStatsProvider).value?.totalAttempts ?? 0);
    final newRating = await ref
        .read(puzzleRepositoryProvider)
        .recordAttempt(
          puzzle: p,
          solved: solved,
          usedHint: _usedHint,
          timeMs: elapsedMs,
          currentRating: currentRating,
          isProvisional: totalPrior < 10,
        );
    await ref
        .read(settingsProvider.notifier)
        .patch((s) => s.copyWith(puzzleRating: newRating));
    await ref
        .read(progressRepositoryProvider)
        .logActivity(
          activityType: 'puzzle',
          referenceId: p.id,
          durationSeconds: (elapsedMs / 1000).round().clamp(10, 300),
        );
    await syncAchievements(ref);
    if (!mounted) return;
    setState(() {
      _sessionAttempted += 1;
      if (solved) _sessionSolved += 1;
      _state = _SolveState.solved;
      _ratingDelta = newRating - currentRating;
      _feedback = solved
          ? 'Solved cleanly! ${p.explanation ?? ''}'
          : 'Completed after retry/hint. ${p.explanation ?? ''}';
    });
    _syncBoard(animate: false);
  }

  void _triggerHint() {
    final p = _puzzle;
    if (p == null || _solutionIdx >= p.solutionUci.length) return;
    setState(() {
      _usedHint = true;
      _hintLevel = (_hintLevel + 1).clamp(1, 2);
      _feedback = _hintLevel == 1
          ? 'Hint: focus on the highlighted piece.'
          : 'Hint: follow the suggested arrow.';
    });
  }

  Future<void> _replaySolution() async {
    final p = _puzzle;
    if (p == null) return;
    Position pos = tryParseFen(p.fen) ?? Chess.initial;
    if (p.setupMoveUci != null) {
      final setup = parseLegalUci(pos, p.setupMoveUci!);
      if (setup != null) pos = pos.play(setup);
    }
    setState(() {
      _state = _SolveState.replaying;
      _position = pos;
      _lastMove = null;
      _feedback = 'Replaying verified solution…';
    });
    _syncBoard(animate: false);
    for (final uci in p.solutionUci) {
      await Future<void>.delayed(const Duration(milliseconds: 620));
      if (!mounted || _puzzle?.id != p.id) return;
      final m = parseLegalUci(_position, uci);
      if (m == null) break;
      setState(() {
        _position = _position.play(m);
        _lastMove = m;
      });
      _syncBoard();
    }
    if (!mounted) return;
    setState(() {
      _state = _SolveState.solved;
      _feedback = p.explanation ?? 'Solution replay finished.';
    });
  }

  void _nextPuzzle() {
    if (_queue.isEmpty) return;
    final nextIdx = _queueIndex + 1;
    if (nextIdx >= _queue.length) {
      _loadQueue();
    } else {
      _queueIndex = nextIdx;
      _startPuzzle(_queue[nextIdx]);
    }
  }

  Future<void> _showSessionSummary() async {
    final cur = ref.read(settingsProvider).puzzleRating;
    final delta = cur - _sessionStartRating;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Session summary'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Solved cleanly: $_sessionSolved / $_sessionAttempted'),
            const SizedBox(height: 6),
            Text(
              'Rating change: ${delta >= 0 ? '+' : ''}$delta ($cur Elo)',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Keep going'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).pop();
            },
            child: const Text('Finish'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    final settings = ref.watch(settingsProvider);
    final p = _puzzle;

    // Validate hint arrow legality strictly on current position
    final shapes = <Shape>{};
    if (p != null && _hintLevel > 0 && _solutionIdx < p.solutionUci.length) {
      final m = parseLegalUci(_position, p.solutionUci[_solutionIdx]);
      if (m is NormalMove) {
        if (_hintLevel == 1) {
          shapes.add(
            Circle(color: dna.accent.withValues(alpha: 0.78), orig: m.from),
          );
        } else {
          shapes.add(
            Arrow(
              color: dna.accent.withValues(alpha: 0.85),
              orig: m.from,
              dest: m.to,
            ),
          );
        }
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.theme != null
              ? puzzleThemeDisplayName(widget.theme!)
              : (widget.mode == 'daily'
                    ? 'Daily puzzle'
                    : (widget.mode == 'review'
                          ? 'Mistake review'
                          : (widget.mode == 'personal'
                                ? 'Personal puzzles'
                                : 'Tactical practice'))),
        ),
        actions: [
          if (_sessionAttempted > 0)
            TextButton(
              onPressed: _showSessionSummary,
              child: Text('$_sessionSolved/$_sessionAttempted'),
            ),
          if (p != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 12),
                child: DnaTag(label: '${p.rating}', color: dna.primary),
              ),
            ),
        ],
      ),
      body: _state == _SolveState.loading
          ? const DnaLoadingBlock(label: 'Preparing puzzle…')
          : (_state == _SolveState.empty || p == null)
          ? Padding(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: DnaEmptyState(
                  icon: widget.mode == 'review'
                      ? Icons.check_circle_outline_rounded
                      : Icons.bookmark_border_rounded,
                  title: widget.mode == 'review'
                      ? 'All caught up!'
                      : (widget.mode == 'personal'
                            ? 'No personal puzzles yet'
                            : 'No puzzles match this filter'),
                  message: widget.mode == 'review'
                      ? 'No spaced-repetition mistakes are due right now. Try adaptive practice instead.'
                      : (widget.mode == 'personal'
                            ? 'Analyze any game with Stockfish and tap “Save puzzle” on a mistake.'
                            : 'Pick another theme or start quick practice.'),
                  actionLabel: 'Back to Practice',
                  onAction: () => Navigator.of(context).pop(),
                ),
              ),
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final boardSize = (constraints.maxWidth - 20).clamp(
                  256.0,
                  456.0,
                );
                final isError = _state == _SolveState.wrong;
                final isSolved = _state == _SolveState.solved;

                return ListView(
                  padding: const EdgeInsets.fromLTRB(10, 4, 10, 24),
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          DnaTag(
                            label: _orientation == Side.white
                                ? 'White to move'
                                : 'Black to move',
                            color: dna.ink,
                            backgroundColor: dna.surfaceMuted,
                          ),
                          DnaTag(label: p.primaryThemeLabel),
                          if (_ratingDelta != null)
                            DnaTag(
                              label:
                                  '${_ratingDelta! >= 0 ? '+' : ''}$_ratingDelta Elo',
                              color: _ratingDelta! >= 0 ? dna.win : dna.loss,
                              backgroundColor:
                                  (_ratingDelta! >= 0 ? dna.win : dna.loss)
                                      .withValues(alpha: 0.14),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Chessboard(
                          size: boardSize,
                          controller: _boardCtrl,
                          orientation: _orientation,
                          onMove: _onMove,
                          shapes: shapes,
                          settings: ChessboardSettings(
                            colorScheme: settings.boardTheme.colorScheme,
                            pieceAssets: pieceSetFromName(settings.pieceSetName)
                                .assets,
                            animationDuration: const Duration(
                              milliseconds: 180,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    DnaSurface(
                      padding: const EdgeInsets.all(12),
                      borderColor: isSolved
                          ? dna.win.withValues(alpha: 0.45)
                          : (isError
                                ? dna.loss.withValues(alpha: 0.45)
                                : dna.border),
                      color: isSolved
                          ? dna.win.withValues(alpha: 0.08)
                          : (isError
                                ? dna.loss.withValues(alpha: 0.06)
                                : dna.surface),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            isSolved
                                ? Icons.check_circle_rounded
                                : (isError
                                      ? Icons.close_rounded
                                      : Icons.lightbulb_outline_rounded),
                            color: isSolved
                                ? dna.win
                                : (isError ? dna.loss : dna.accent),
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _feedback,
                              style: context.textStyles.bodyMedium?.copyWith(
                                color: dna.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (isSolved)
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _replaySolution,
                              icon: const Icon(Icons.replay_rounded, size: 17),
                              label: const Text('Replay'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: _nextPuzzle,
                              icon: const Icon(
                                Icons.arrow_forward_rounded,
                                size: 17,
                              ),
                              label: const Text('Next puzzle'),
                            ),
                          ),
                        ],
                      )
                    else
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _triggerHint,
                              icon: const Icon(
                                Icons.tips_and_updates_outlined,
                                size: 17,
                              ),
                              label: Text(
                                _hintLevel == 0 ? 'Hint' : 'Show arrow',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _startPuzzle(p),
                              icon: const Icon(Icons.refresh_rounded, size: 17),
                              label: const Text('Reset'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.outlined(
                            tooltip: 'Show solution',
                            onPressed: _replaySolution,
                            icon: const Icon(
                              Icons.visibility_outlined,
                              size: 19,
                            ),
                          ),
                        ],
                      ),
                  ],
                );
              },
            ),
    );
  }
}
