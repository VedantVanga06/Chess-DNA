import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/chess/chess_utils.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/board_themes.dart';
import '../../../core/theme/chess_dna_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../data/curriculum_data.dart';

class LessonPlayerScreen extends ConsumerStatefulWidget {
  const LessonPlayerScreen({super.key, required this.lessonId});
  final String lessonId;

  @override
  ConsumerState<LessonPlayerScreen> createState() => _LessonPlayerScreenState();
}

class _LessonPlayerScreenState extends ConsumerState<LessonPlayerScreen> {
  ChessLesson? _lesson;
  int _stepIdx = 0;
  bool _inQuiz = false;
  bool _completed = false;
  bool _stepSolved = false;
  String? _feedback;
  int? _selectedOption;
  bool _quizAnswered = false;
  late ChessboardController _boardCtrl;
  Position _pos = Chess.initial;
  Move? _lastMove;

  @override
  void initState() {
    super.initState();
    _lesson = ChessCurriculum.byId(widget.lessonId);
    _boardCtrl = ChessboardController(
      game: GameData(
        fen: Chess.initial.fen,
        playerSide: PlayerSide.none,
        sideToMove: Side.white,
        validMoves: const {},
      ),
    );
    if (_lesson != null) {
      _loadStep(0);
    }
  }

  @override
  void dispose() {
    _boardCtrl.dispose();
    super.dispose();
  }

  void _loadStep(int idx) {
    final step = _lesson!.steps[idx];
    final pos = tryParseFen(step.fen) ?? Chess.initial;
    setState(() {
      _stepIdx = idx;
      _pos = pos;
      _lastMove = null;
      _stepSolved = !step.isInteractive;
      _feedback = null;
    });
    _syncBoard(animate: false);
  }

  void _syncBoard({bool animate = true}) {
    final step = _lesson!.steps[_stepIdx];
    final interactive = step.isInteractive && !_stepSolved;
    _boardCtrl.updatePosition(
      GameData(
        fen: _pos.fen,
        playerSide: interactive
            ? (_pos.turn == Side.white ? PlayerSide.white : PlayerSide.black)
            : PlayerSide.none,
        sideToMove: _pos.turn,
        validMoves: interactive ? legalMovesFor(_pos) : const {},
        lastMove: _lastMove,
        kingSquareInCheck: _pos.isCheck ? _pos.board.kingOf(_pos.turn) : null,
      ),
      animate: animate,
    );
  }

  void _onMove(Move move, {bool? viaDragAndDrop}) {
    final step = _lesson!.steps[_stepIdx];
    if (!step.isInteractive || _stepSolved) return;
    final expected = step.expectedMovesUci.first;
    if (move.uci == expected) {
      setState(() {
        _pos = _pos.play(move);
        _lastMove = move;
        _stepSolved = true;
        _feedback = 'Correct! Nice move.';
      });
      _syncBoard();
      ref
          .read(learnRepositoryProvider)
          .saveStepProgress(
            lessonId: _lesson!.id,
            stepIndex: _stepIdx,
            totalSteps: _lesson!.steps.length,
          );
    } else {
      setState(() {
        _feedback = 'Try a different move — re-read the hint or follow the arrow guide.';
      });
    }
  }

  Future<void> _nextOrQuiz() async {
    final lesson = _lesson!;
    if (_stepIdx + 1 < lesson.steps.length) {
      _loadStep(_stepIdx + 1);
    } else {
      setState(() => _inQuiz = true);
    }
  }

  Future<void> _finishLesson(int score) async {
    final lesson = _lesson!;
    await ref
        .read(learnRepositoryProvider)
        .saveStepProgress(
          lessonId: lesson.id,
          stepIndex: lesson.steps.length - 1,
          totalSteps: lesson.steps.length,
          completed: true,
          quizScore: score,
          quizTotal: lesson.quiz.length,
        );
    await ref
        .read(progressRepositoryProvider)
        .logActivity(
          activityType: 'lesson',
          referenceId: lesson.id,
          durationSeconds: lesson.estimatedMinutes * 60,
        );
    await syncAchievements(ref);
    if (!mounted) return;
    setState(() => _completed = true);
  }

  @override
  Widget build(BuildContext context) {
    final lesson = _lesson;
    final dna = context.dna;
    final settings = ref.watch(settingsProvider);

    if (lesson == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Lesson')),
        body: const Center(child: DnaErrorState(message: 'Lesson not found.')),
      );
    }

    if (_completed) {
      return Scaffold(
        appBar: AppBar(title: Text(lesson.title)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: DnaSurface(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.workspace_premium_rounded,
                    size: 48,
                    color: dna.accent,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Lesson complete',
                    style: context.textStyles.headlineSmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    lesson.objective,
                    textAlign: TextAlign.center,
                    style: context.textStyles.bodyMedium,
                  ),
                  const SizedBox(height: 20),
                  if (lesson.followUpTheme != null)
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          context.push(
                            '/practice/solve?theme=${lesson.followUpTheme}',
                          );
                        },
                        child: const Text('Practice follow-up puzzles'),
                      ),
                    ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Back to curriculum'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (_inQuiz) {
      final q = lesson.quiz.first;
      return Scaffold(
        appBar: AppBar(title: const Text('Knowledge check')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const EyebrowLabel('Verify understanding'),
            const SizedBox(height: 8),
            Text(q.question, style: context.textStyles.headlineSmall),
            const SizedBox(height: 18),
            ...List.generate(q.options.length, (i) {
              final isSelected = _selectedOption == i;
              final isCorrect = i == q.correctIndex;
              Color border = dna.border;
              Color bg = dna.surface;
              if (_quizAnswered) {
                if (isCorrect) {
                  border = dna.win;
                  bg = dna.win.withValues(alpha: 0.1);
                } else if (isSelected && !isCorrect) {
                  border = dna.loss;
                  bg = dna.loss.withValues(alpha: 0.1);
                }
              } else if (isSelected) {
                border = dna.primary;
                bg = dna.primarySoft;
              }
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: DnaSurface(
                  color: bg,
                  borderColor: border,
                  padding: const EdgeInsets.all(14),
                  onTap: _quizAnswered
                      ? null
                      : () => setState(() => _selectedOption = i),
                  child: Text(
                    q.options[i],
                    style: context.textStyles.bodyLarge,
                  ),
                ),
              );
            }),
            if (_quizAnswered) ...[
              const SizedBox(height: 6),
              DnaSurface(
                color: dna.primarySoft,
                padding: const EdgeInsets.all(14),
                child: Text(
                  q.explanation,
                  style: context.textStyles.bodyMedium?.copyWith(
                    color: dna.ink,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _selectedOption == null
                    ? null
                    : () {
                        if (!_quizAnswered) {
                          setState(() => _quizAnswered = true);
                        } else {
                          _finishLesson(
                            _selectedOption == q.correctIndex ? 1 : 0,
                          );
                        }
                      },
                child: Text(_quizAnswered ? 'Complete lesson' : 'Check answer'),
              ),
            ),
          ],
        ),
      );
    }

    final step = lesson.steps[_stepIdx];
    final shapes = <Shape>{};
    if (step.arrowUci != null && !_stepSolved) {
      final m = Move.parse(step.arrowUci!);
      if (m is NormalMove) {
        shapes.add(
          Arrow(
            color: dna.accent.withValues(alpha: 0.72),
            orig: m.from,
            dest: m.to,
          ),
        );
      }
    }
    for (final sqName in step.highlightSquares) {
      final sq = Square.parse(sqName);
      if (sq != null) {
        shapes.add(
          Circle(color: dna.primary.withValues(alpha: 0.65), orig: sq),
        );
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('Step ${_stepIdx + 1} of ${lesson.steps.length}'),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final boardSize = (constraints.maxWidth - 24).clamp(260.0, 440.0);
          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 28),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    EyebrowLabel(
                      'Level ${lesson.level} · ${lesson.levelTitle}',
                    ),
                    const SizedBox(height: 2),
                    Text(step.title, style: context.textStyles.titleLarge),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(
                      value:
                          (_stepIdx + (_stepSolved ? 1 : 0)) /
                          (lesson.steps.length + 1),
                      minHeight: 5,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Chessboard(
                    size: boardSize,
                    controller: _boardCtrl,
                    orientation: step.orientationWhite
                        ? Side.white
                        : Side.black,
                    onMove: _onMove,
                    shapes: shapes,
                    settings: ChessboardSettings(
                      colorScheme: settings.boardTheme.colorScheme,
                      pieceAssets: pieceSetFromName(settings.pieceSetName)
                          .assets,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              DnaSurface(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(step.instruction, style: context.textStyles.bodyLarge),
                    if (_feedback != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _feedback!,
                        style: context.textStyles.bodyMedium?.copyWith(
                          color: _stepSolved ? dna.win : dna.mistake,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _stepSolved ? _nextOrQuiz : null,
                  child: Text(
                    _stepIdx + 1 < lesson.steps.length
                        ? 'Next step'
                        : 'Take knowledge check',
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
