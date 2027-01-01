import '../../analyze/domain/analytics_engine.dart';
import '../../analyze/domain/dna_profile_engine.dart';
import '../../learn/data/curriculum_data.dart';
import '../../learn/data/learn_repository.dart';
import '../../practice/data/puzzle_repository.dart';

enum CoachGoal {
  balanced(
    'Balanced growth',
    'Steady progress across tactics, openings, and endgames',
  ),
  reduceBlunders('Stop blundering', 'Tactical vigilance and pre-move checks'),
  openings('Sharper openings', 'Build dependable repertoire habits'),
  endgames('Convert endgames', 'Turn advantages into clean wins');

  const CoachGoal(this.label, this.description);
  final String label;
  final String description;

  static CoachGoal fromName(String? value) => CoachGoal.values.firstWhere(
    (g) => g.name == value,
    orElse: () => CoachGoal.balanced,
  );
}

enum CoachTaskType { puzzle, lesson, review, opening }

class CoachTask {
  const CoachTask({
    required this.id,
    required this.type,
    required this.title,
    required this.minutes,
    required this.whyRecommended,
    required this.route,
    this.themeFilter,
    this.lessonId,
  });

  final String id;
  final CoachTaskType type;
  final String title;
  final int minutes;
  final String whyRecommended;
  final String route;
  final String? themeFilter;
  final String? lessonId;
}

class CoachPlan {
  const CoachPlan({
    required this.headline,
    required this.prioritySummary,
    required this.durationMinutes,
    required this.dailyTasks,
    required this.weeklyFocus,
    required this.evidenceNote,
    this.isBeginnerTier = false,
  });

  final String headline;
  final String prioritySummary;
  final int durationMinutes;
  final List<CoachTask> dailyTasks;
  final List<String> weeklyFocus;
  final String evidenceNote;
  final bool isBeginnerTier;

  int get totalTaskMinutes =>
      dailyTasks.fold<int>(0, (sum, task) => sum + task.minutes);
}

/// Abstract coaching interface so optional external/AI coaches could plug in later
/// without changing core app dependencies or making offline coaching impossible.
abstract class CoachingProvider {
  CoachPlan generatePlan({
    required AnalyticsSummary analytics,
    required PlayerDnaProfile dna,
    required PuzzleStats puzzleStats,
    required Map<String, LessonProgressRecord> lessonProgress,
    required int dailyMinutes,
    required CoachGoal goal,
    required int puzzleRating,
    int? currentPlayerRating,
  });
}

/// Deterministic, transparent, zero-API-key evidence-based Chess DNA coach.
class RuleBasedCoachEngine implements CoachingProvider {
  const RuleBasedCoachEngine();

  /// Computes exact non-negative durations `(puzzle, lesson, review)` whose sum
  /// strictly equals [totalMinutes].
  static (int puzzle, int lesson, int review) allocateMinutes(
    int totalMinutes, {
    required bool hasLesson,
    required bool hasReview,
  }) {
    final total = totalMinutes.clamp(5, 60);
    if (total <= 5) return (total, 0, 0);
    if (!hasLesson && !hasReview) return (total, 0, 0);

    if (hasLesson && hasReview) {
      return switch (total) {
        10 => (4, 3, 3),
        15 => (6, 5, 4),
        20 => (8, 7, 5),
        30 => (12, 10, 8),
        _ => () {
          final review = (total * 0.27).round().clamp(1, total - 2);
          final lesson = (total * 0.33).round().clamp(1, total - review - 1);
          final puzzle = total - review - lesson;
          return (puzzle, lesson, review);
        }(),
      };
    }
    if (hasLesson) {
      final lesson = switch (total) {
        10 => 5,
        15 => 7,
        20 => 9,
        30 => 14,
        _ => (total * 0.45).round().clamp(1, total - 1),
      };
      return (total - lesson, lesson, 0);
    }
    final review = switch (total) {
      10 => 4,
      15 => 6,
      20 => 8,
      30 => 12,
      _ => (total * 0.40).round().clamp(1, total - 1),
    };
    return (total - review, 0, review);
  }

  @override
  CoachPlan generatePlan({
    required AnalyticsSummary analytics,
    required PlayerDnaProfile dna,
    required PuzzleStats puzzleStats,
    required Map<String, LessonProgressRecord> lessonProgress,
    required int dailyMinutes,
    required CoachGoal goal,
    required int puzzleRating,
    int? currentPlayerRating,
  }) {
    final minutes = dailyMinutes.clamp(5, 60);
    final isBeginner =
        (currentPlayerRating != null && currentPlayerRating < 900) ||
        (analytics.totalGames == 0 && puzzleStats.totalAttempts < 5);
    final isProvisionalPuzzle = puzzleStats.totalAttempts < 10;

    final tasks = <CoachTask>[];
    final weekly = <String>[];

    // Pick next unfinished lesson tailored to rating band & evidence.
    ChessLesson? nextLesson;
    String lessonReason;

    if (analytics.totalGames == 0) {
      nextLesson = _firstUnfinished(lessonProgress, [1, 2, 3]);
      lessonReason =
          'No games imported yet — starting with core foundations builds strong instincts immediately.';
    } else if (isBeginner) {
      // Lower-rated players gain most from piece safety, checks/captures, and blunder checks.
      nextLesson =
          _firstUnfinished(lessonProgress, [1, 3, 6]) ??
          _firstUnfinished(lessonProgress, [2, 5, 4]);
      lessonReason = currentPlayerRating != null
          ? 'Tailored for your ~$currentPlayerRating rating: securing pieces and basic tactics prevent the biggest point swings.'
          : 'Core piece-safety and basic tactical checks deliver the fastest practical gains.';
    } else if (goal == CoachGoal.endgames || _isWeakest(dna, 'endgame')) {
      nextLesson =
          _firstUnfinished(lessonProgress, [5, 6, 4]) ??
          _firstUnfinished(lessonProgress, [1, 2, 3]);
      lessonReason = _isWeakest(dna, 'endgame')
          ? 'Your analyzed endgames show the largest room for accuracy gains.'
          : 'Matched to your chosen Endgame Conversion goal.';
    } else if (goal == CoachGoal.openings || _isWeakest(dna, 'opening')) {
      nextLesson =
          _firstUnfinished(lessonProgress, [2, 4, 3]) ??
          _firstUnfinished(lessonProgress, [1, 5, 6]);
      lessonReason = _isWeakest(dna, 'opening')
          ? 'Your opening phase scores lower than your other analyzed phases.'
          : 'Matched to your chosen Opening Repertoire goal.';
    } else if (goal == CoachGoal.reduceBlunders ||
        _isWeakest(dna, 'tactical')) {
      nextLesson =
          _firstUnfinished(lessonProgress, [3, 6, 1]) ??
          _firstUnfinished(lessonProgress, [2, 4, 5]);
      lessonReason = _isWeakest(dna, 'tactical')
          ? 'Tactical awareness is currently your top improvement priority based on available evidence.'
          : 'Selected to sharpen forcing-move scans and cut avoidable blunders.';
    } else {
      nextLesson = _firstUnfinished(lessonProgress, [1, 2, 3, 4, 5, 6]);
      lessonReason =
          'Balanced progression through the next uncompleted curriculum topic.';
    }

    // Identify weakest puzzle theme if enough attempts exist.
    String? weakTheme;
    double? weakThemeAcc;
    for (final e in puzzleStats.themeAccuracy.entries) {
      if (weakThemeAcc == null || e.value < weakThemeAcc) {
        weakTheme = e.key;
        weakThemeAcc = e.value;
      }
    }

    // Check fast time-control share (Blitz/Bullet) to advise longer games for beginners.
    final fastGames = analytics.bySpeed
        .where(
          (s) =>
              s.label.toLowerCase() == 'blitz' ||
              s.label.toLowerCase() == 'bullet',
        )
        .fold<int>(0, (acc, s) => acc + s.games);
    final playsMostlyFast =
        analytics.totalGames >= 5 && (fastGames / analytics.totalGames) >= 0.60;

    final includeReview = analytics.totalGames > 0 && minutes >= 15;
    final (puzzleMin, lessonMin, reviewMin) = allocateMinutes(
      minutes,
      hasLesson: nextLesson != null && minutes >= 10,
      hasReview: includeReview,
    );

    if (puzzleMin > 0) {
      if (puzzleStats.dueReviewCount > 0) {
        final due = puzzleStats.dueReviewCount;
        tasks.add(
          CoachTask(
            id: 'puzzle_review_due',
            type: CoachTaskType.puzzle,
            title: 'Review missed puzzles',
            minutes: puzzleMin,
            whyRecommended:
                '$due missed ${due == 1 ? 'puzzle is' : 'puzzles are'} ready for a quick second try.',
            route: '/practice/solve?mode=review',
          ),
        );
      } else if (isProvisionalPuzzle && isBeginner) {
        tasks.add(
          CoachTask(
            id: 'puzzle_beginner_warmup',
            type: CoachTaskType.puzzle,
            title: 'Beginner checkmate & piece safety',
            minutes: puzzleMin,
            whyRecommended: puzzleStats.totalAttempts == 0
                ? 'Start with approachable hanging-piece and mate-in-1 puzzles to find your starting level.'
                : '${puzzleStats.totalAttempts}/10 warmup puzzles done — keep going to settle your puzzle rating.',
            route: '/practice/solve?difficulty=beginner',
            themeFilter: 'hangingPiece',
          ),
        );
      } else {
        final chosenTheme =
            weakTheme ??
            (isBeginner
                ? 'hangingPiece'
                : (goal == CoachGoal.endgames ? 'endgame' : 'fork'));
        final themeWhy = weakTheme != null
            ? 'Your recent accuracy on ${_prettyTheme(weakTheme)} is ${weakThemeAcc!.toStringAsFixed(0)}% — targeting weak motifs pays off fastest.'
            : (isBeginner
                  ? 'Spotting undefended pieces before moving is the highest-impact habit below 900.'
                  : 'Building forcing patterns around your ${isProvisionalPuzzle ? 'estimated ' : ''}$puzzleRating puzzle rating.');
        tasks.add(
          CoachTask(
            id: 'puzzle_$chosenTheme',
            type: CoachTaskType.puzzle,
            title: 'Practice: ${_prettyTheme(chosenTheme)}',
            minutes: puzzleMin,
            whyRecommended: themeWhy,
            route: isBeginner && weakTheme == null
                ? '/practice/solve?theme=$chosenTheme&difficulty=beginner'
                : '/practice/solve?theme=$chosenTheme',
            themeFilter: chosenTheme,
          ),
        );
      }
    }

    if (lessonMin > 0 && nextLesson != null) {
      tasks.add(
        CoachTask(
          id: 'lesson_${nextLesson.id}',
          type: CoachTaskType.lesson,
          title: nextLesson.title,
          minutes: lessonMin,
          whyRecommended: lessonReason,
          route: '/learn/lesson/${nextLesson.id}',
          lessonId: nextLesson.id,
        ),
      );
    }

    if (reviewMin > 0) {
      final focusOp = analytics.focusOpening;
      final unanalyzedCount = analytics.totalGames - analytics.analyzedCount;
      if (focusOp != null && goal == CoachGoal.openings && !focusOp.isLowSample) {
        tasks.add(
          CoachTask(
            id: 'opening_${focusOp.eco ?? focusOp.label}',
            type: CoachTaskType.opening,
            title: 'Inspect ${focusOp.label} games',
            minutes: reviewMin,
            whyRecommended:
                '${focusOp.winRate.toStringAsFixed(0)}% wins across ${focusOp.games} ${focusOp.games == 1 ? 'game' : 'games'} — check early mistakes before changing openings.',
            route: '/analyze?tab=openings',
          ),
        );
      } else {
        tasks.add(
          CoachTask(
            id: 'review_bulk_or_game',
            type: CoachTaskType.review,
            title: unanalyzedCount >= 5
                ? 'Analyze & review recent losses'
                : 'Review 1 critical turning point',
            minutes: reviewMin,
            whyRecommended: unanalyzedCount > 0
                ? '$unanalyzedCount ${unanalyzedCount == 1 ? 'game hasn’t' : 'games haven’t'} been reviewed yet. Run a Quick scan or step through a recent loss.'
                : 'Revisit a critical turning point and retry the move before checking Stockfish’s line.',
            route: '/analyze?tab=games',
          ),
        );
      }
    }

    // Build honest, actionable weekly focus bullets
    if (analytics.totalGames == 0) {
      weekly.add(
        'Import your Chess.com or Lichess games so coaching adapts to your actual positions.',
      );
      weekly.add(
        'Solve 5–10 starter puzzles to dial in your puzzle level.',
      );
      weekly.add('Finish Level 1 Foundations interactive lessons at your own pace.');
    } else {
      if (analytics.analyzedCount < 5) {
        weekly.add(
          'Scan 5–10 recent games with Quick analysis (${analytics.analyzedCount} done so far) to build your Chess DNA.',
        );
      }
      if (isBeginner) {
        weekly.add(
          'Before every move, run a 3-second check: checks, captures, and undefended pieces.',
        );
      }
      if (playsMostlyFast && (isBeginner || goal == CoachGoal.reduceBlunders)) {
        weekly.add(
          'Most imported games are Blitz/Bullet ($fastGames/${analytics.totalGames}). Mix in 10+0 or 15+10 Rapid so you have time to spot threats.',
        );
      }
      if (analytics.focusOpening != null && !analytics.focusOpening!.isLowSample) {
        weekly.add(
          'Review losses in ${analytics.focusOpening!.label} (${analytics.focusOpening!.games} games) — verify whether early moves or middlegame blunders caused drops.',
        );
      }
      if (weakTheme != null) {
        weekly.add(
          'Drill ${_prettyTheme(weakTheme)} puzzles until accuracy holds above 70%.',
        );
      }
      if (analytics.timeManagement != null &&
          analytics.timeManagement!.lowTimeGames >= 2) {
        weekly.add(
          'Watch clock pacing: ${analytics.timeManagement!.lowTimeGames} games dipped under 10% time remaining.',
        );
      }
      if (weekly.isEmpty) {
        weekly.add(
          'Keep steady daily puzzle practice and review your toughest loss each week.',
        );
      }
    }

    final topPriority = dna.priorities.firstOrNull;
    final hasGames = analytics.totalGames > 0;
    final hasRating = currentPlayerRating != null && currentPlayerRating > 0;
    final headline = !hasGames
        ? 'Build fundamentals & daily tactics'
        : (isBeginner && analytics.analyzedCount < 3
              ? 'Stop one-move blunders first'
              : (topPriority != null
                    ? 'Focus on ${topPriority.label.toLowerCase()}'
                    : 'Analyze more games to unlock priorities'));

    final completedLessons =
        lessonProgress.values.where((p) => p.isCompleted).length;
    final evidence = !hasGames
        ? 'Starter plan — import your games anytime to unlock personalized insights.'
        : 'Based on ${analytics.totalGames} ${analytics.totalGames == 1 ? 'game' : 'games'} (${analytics.analyzedCount} analyzed), '
              '${puzzleStats.totalAttempts} puzzle ${puzzleStats.totalAttempts == 1 ? 'attempt' : 'attempts'}${isProvisionalPuzzle ? ' (provisional rating)' : ''}, '
              '${hasRating ? '~$currentPlayerRating rating, ' : ''}'
              'and $completedLessons completed ${completedLessons == 1 ? 'lesson' : 'lessons'}.';

    final String prioritySummary;
    if (!hasGames) {
      prioritySummary = puzzleStats.totalAttempts == 0
          ? 'Start with 5–10 short puzzles and the Level 1 Foundations lesson, or import your games whenever you’re ready for tailored feedback.'
          : 'You’ve tried ${puzzleStats.totalAttempts} ${puzzleStats.totalAttempts == 1 ? 'puzzle' : 'puzzles'} so far. Keep building tactical instincts, or import games to unlock move-by-move coaching.';
    } else if (isBeginner && analytics.analyzedCount < 3) {
      final analyzedPhrase = analytics.analyzedCount == 0
          ? 'None of your games are analyzed yet.'
          : 'Only ${analytics.analyzedCount} ${analytics.analyzedCount == 1 ? 'game is' : 'games are'} analyzed so far.';
      final ratingPhrase = hasRating
          ? 'At ~$currentPlayerRating, scanning'
          : 'Scanning';
      final reviewTarget = analytics.totalGames >= 5
          ? '5 recent losses'
          : 'your recent games';
      prioritySummary =
          '$analyzedPhrase $ratingPhrase for hanging pieces and reviewing $reviewTarget gives the clearest next steps.';
    } else {
      prioritySummary =
          topPriority?.insight ??
          'Consistent short sessions combining targeted tactics and one reviewed game drive steady growth.';
    }

    return CoachPlan(
      headline: headline,
      prioritySummary: prioritySummary,
      durationMinutes: minutes,
      dailyTasks: tasks,
      weeklyFocus: weekly,
      evidenceNote: evidence,
      isBeginnerTier: isBeginner,
    );
  }

  static ChessLesson? _firstUnfinished(
    Map<String, LessonProgressRecord> progress,
    List<int> levelOrder,
  ) {
    for (final lvl in levelOrder) {
      for (final lesson in ChessCurriculum.byLevel(lvl)) {
        if (progress[lesson.id]?.isCompleted != true) return lesson;
      }
    }
    return null;
  }

  static bool _isWeakest(PlayerDnaProfile dna, String id) {
    if (dna.priorities.isEmpty) return false;
    return dna.priorities.first.id == id;
  }

  static String _prettyTheme(String raw) => switch (raw) {
    'mateIn1' => 'Mate in 1',
    'mateIn2' => 'Mate in 2',
    'mateIn3' => 'Mate in 3',
    'fork' => 'Forks',
    'pin' => 'Pins',
    'skewer' => 'Skewers',
    'discoveredAttack' => 'Discovered Attacks',
    'doubleCheck' => 'Double Check',
    'hangingPiece' => 'Hanging Pieces',
    'deflection' => 'Deflection',
    'attraction' => 'Decoy & Attraction',
    'backRankMate' => 'Back-Rank Mates',
    'defensiveMove' => 'Defense',
    'promotion' => 'Promotion',
    'endgame' => 'Endgame Tactics',
    'quietMove' => 'Quiet Moves',
    _ => raw
        .replaceAllMapped(
          RegExp(r'([a-z])([A-Z])'),
          (m) => '${m[1]} ${m[2]}',
        )
        .replaceFirstMapped(
          RegExp(r'^[a-z]'),
          (m) => m[0]!.toUpperCase(),
        ),
  };
}
