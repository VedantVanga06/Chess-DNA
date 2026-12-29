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
    required this.type,
    required this.title,
    required this.minutes,
    required this.whyRecommended,
    required this.route,
    this.themeFilter,
    this.lessonId,
  });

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
  });

  final String headline;
  final String prioritySummary;
  final int durationMinutes;
  final List<CoachTask> dailyTasks;
  final List<String> weeklyFocus;
  final String evidenceNote;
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
  });
}

/// Deterministic, transparent, zero-API-key evidence-based Chess DNA coach.
class RuleBasedCoachEngine implements CoachingProvider {
  const RuleBasedCoachEngine();

  @override
  CoachPlan generatePlan({
    required AnalyticsSummary analytics,
    required PlayerDnaProfile dna,
    required PuzzleStats puzzleStats,
    required Map<String, LessonProgressRecord> lessonProgress,
    required int dailyMinutes,
    required CoachGoal goal,
    required int puzzleRating,
  }) {
    final minutes = dailyMinutes.clamp(5, 30);
    final tasks = <CoachTask>[];
    final weekly = <String>[];

    // Pick next unfinished lesson relevant to user's weakness/goal
    ChessLesson? nextLesson;
    String lessonReason;

    if (analytics.totalGames == 0) {
      // Strong first-time user beginner path without inventing weaknesses
      nextLesson = _firstUnfinished(lessonProgress, [1, 2, 3]);
      lessonReason = 'No games imported yet — starting with core foundations builds strong instincts immediately.';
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

    // Identify weakest puzzle theme if enough attempts exist
    String? weakTheme;
    double? weakThemeAcc;
    for (final e in puzzleStats.themeAccuracy.entries) {
      if (weakThemeAcc == null || e.value < weakThemeAcc) {
        weakTheme = e.key;
        weakThemeAcc = e.value;
      }
    }

    // Allocate timed blocks summing cleanly to the chosen daily budget
    if (minutes <= 5) {
      tasks.add(
        CoachTask(
          type: CoachTaskType.puzzle,
          title: puzzleStats.dueReviewCount > 0
              ? 'Review due tactical mistakes'
              : (weakTheme != null
                    ? 'Focused ${_prettyTheme(weakTheme)} drills'
                    : 'Daily tactical warm-up'),
          minutes: 5,
          whyRecommended: puzzleStats.dueReviewCount > 0
              ? '${puzzleStats.dueReviewCount} spaced-repetition puzzle(s) are due today.'
              : (weakTheme != null
                    ? 'Accuracy in ${_prettyTheme(weakTheme)} is ${weakThemeAcc!.toStringAsFixed(0)}% across recent attempts.'
                    : 'Short daily calculation keeps pattern recognition sharp without fatigue.'),
          route: puzzleStats.dueReviewCount > 0
              ? '/practice/solve?mode=review'
              : '/practice/solve?mode=daily',
          themeFilter: weakTheme,
        ),
      );
    } else {
      final puzzleMin = minutes >= 20 ? 10 : (minutes >= 15 ? 7 : 5);
      final reviewMin = (analytics.totalGames > 0 && minutes >= 15)
          ? (minutes >= 30 ? 10 : 5)
          : 0;
      final lessonMin = (minutes - puzzleMin - reviewMin).clamp(4, 15);

      if (puzzleStats.dueReviewCount > 0) {
        tasks.add(
          CoachTask(
            type: CoachTaskType.puzzle,
            title: 'Spaced-repetition mistake review',
            minutes: puzzleMin,
            whyRecommended:
                '${puzzleStats.dueReviewCount} previously missed puzzle(s) are scheduled for recall reinforcement.',
            route: '/practice/solve?mode=review',
          ),
        );
      } else {
        final chosenTheme =
            weakTheme ?? (goal == CoachGoal.endgames ? 'endgame' : 'fork');
        final themeWhy = weakTheme != null
            ? 'Your recent accuracy on ${_prettyTheme(weakTheme)} is ${weakThemeAcc!.toStringAsFixed(0)}% — targeting weak motifs pays off fastest.'
            : 'Building core forcing patterns around your ~$puzzleRating puzzle rating.';
        tasks.add(
          CoachTask(
            type: CoachTaskType.puzzle,
            title: 'Practice: ${_prettyTheme(chosenTheme)}',
            minutes: puzzleMin,
            whyRecommended: themeWhy,
            route: '/practice/solve?theme=$chosenTheme',
            themeFilter: chosenTheme,
          ),
        );
      }

      if (nextLesson != null) {
        tasks.add(
          CoachTask(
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
        if (focusOp != null && goal == CoachGoal.openings) {
          tasks.add(
            CoachTask(
              type: CoachTaskType.opening,
              title: 'Inspect ${focusOp.label} games',
              minutes: reviewMin,
              whyRecommended:
                  '${focusOp.winRate.toStringAsFixed(0)}% win rate in ${focusOp.games} games (small-sample hint; check early mistakes before changing openings).',
              route: '/analyze?tab=openings',
            ),
          );
        } else {
          tasks.add(
            CoachTask(
              type: CoachTaskType.review,
              title: 'Review 1 recent game with Stockfish',
              minutes: reviewMin,
              whyRecommended: analytics.analyzedCount < analytics.totalGames
                  ? '${analytics.totalGames - analytics.analyzedCount} imported game(s) still lack engine analysis. Finding 1–2 turning points beats endless blitz.'
                  : 'Revisit a critical turning point and retry the move before viewing the engine line.',
              route: '/analyze?tab=games',
            ),
          );
        }
      }
    }

    // Build honest weekly focus bullets
    if (analytics.totalGames == 0) {
      weekly.add(
        'Import your Chess.com or Lichess games so recommendations adapt to real mistakes.',
      );
      weekly.add(
        'Solve 5–10 daily puzzles to establish an accurate starting puzzle rating.',
      );
      weekly.add('Complete Level 1 & 2 interactive lessons at your own pace.');
    } else {
      if (analytics.analyzedCount < 3) {
        weekly.add(
          'Run Quick Stockfish analysis on at least 3 games to unlock phase & DNA scores.',
        );
      }
      if (analytics.focusOpening != null) {
        weekly.add(
          'Review losses in ${analytics.focusOpening!.label} (${analytics.focusOpening!.games} games) — verify whether early moves or middlegame tactics caused drops.',
        );
      }
      if (weakTheme != null) {
        weekly.add(
          'Drill ${_prettyTheme(weakTheme)} puzzles until accuracy rises above 70%.',
        );
      }
      if (analytics.timeManagement != null &&
          analytics.timeManagement!.lowTimeGames >= 2) {
        weekly.add(
          'Watch clock pacing: ${analytics.timeManagement!.lowTimeGames} recent games dipped into low time (<10% remaining).',
        );
      }
      if (weekly.isEmpty) {
        weekly.add(
          'Maintain daily puzzle consistency and review your toughest game of the week.',
        );
      }
    }

    final topPriority = dna.priorities.firstOrNull;
    final headline = analytics.totalGames == 0
        ? 'Start with fundamentals & daily tactics'
        : (topPriority != null
              ? 'Focus on ${topPriority.label.toLowerCase()}'
              : 'Build your analyzed evidence base');

    final evidence = analytics.totalGames == 0
        ? 'Beginner starter plan (no external games imported yet — no weaknesses invented).'
        : 'Generated from ${analytics.totalGames} games (${analytics.analyzedCount} Stockfish-analyzed), ${puzzleStats.totalAttempts} puzzle attempts, and ${lessonProgress.values.where((p) => p.isCompleted).length} completed lessons.';

    return CoachPlan(
      headline: headline,
      prioritySummary: topPriority?.insight ?? 'Consistent short sessions combining tactical recall and one reviewed game drive steady growth.',
      durationMinutes: minutes,
      dailyTasks: tasks,
      weeklyFocus: weekly,
      evidenceNote: evidence,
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
    'hangingPiece' => 'Hanging Pieces',
    'deflection' => 'Deflection',
    'attraction' => 'Decoy & Attraction',
    'backRankMate' => 'Back-Rank Mates',
    'defensiveMove' => 'Defense',
    'promotion' => 'Promotion',
    'endgame' => 'Endgame Tactics',
    'quietMove' => 'Quiet Moves',
    _ => raw,
  };
}
