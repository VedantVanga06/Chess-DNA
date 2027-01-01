import 'package:sqflite/sqflite.dart';

import '../../../core/db/app_database.dart';
import '../../../core/utils/formatters.dart';

class AchievementDef {
  const AchievementDef({
    required this.id,
    required this.title,
    required this.description,
    required this.iconName,
  });
  final String id;
  final String title;
  final String description;
  final String iconName;
}

class DayActivitySummary {
  const DayActivitySummary({
    required this.totalCount,
    required this.totalSeconds,
    required this.byType,
  });

  final int totalCount;
  final int totalSeconds;
  final Map<String, int> byType;

  int get minutes => totalSeconds <= 0 ? 0 : (totalSeconds / 60).ceil();
}

class ProgressSnapshot {
  const ProgressSnapshot({
    required this.currentStreakDays,
    required this.longestStreakDays,
    required this.todayMinutes,
    required this.weeklyActivities,
    required this.heatmapCounts, // dayKey -> count (last 84 days)
    required this.daySummaries,
    required this.unlockedAchievements,
  });

  final int currentStreakDays;
  final int longestStreakDays;
  final int todayMinutes;
  final int weeklyActivities;
  final Map<String, int> heatmapCounts;
  final Map<String, DayActivitySummary> daySummaries;
  final Set<String> unlockedAchievements;
}

class ProgressRepository {
  ProgressRepository(this._appDb);
  final AppDatabase _appDb;
  Database get _db => _appDb.raw;

  static const List<AchievementDef> allAchievements = [
    AchievementDef(
      id: 'first_puzzle',
      title: 'First Tactic',
      description: 'Solve your first tactical puzzle.',
      iconName: 'extension',
    ),
    AchievementDef(
      id: 'puzzle_25',
      title: 'Pattern Builder',
      description: 'Complete 25 puzzle attempts.',
      iconName: 'bolt',
    ),
    AchievementDef(
      id: 'first_lesson',
      title: 'Student of the Game',
      description: 'Complete your first interactive lesson.',
      iconName: 'menu_book',
    ),
    AchievementDef(
      id: 'level_clear',
      title: 'Curriculum Milestone',
      description: 'Complete 5 interactive lessons.',
      iconName: 'school',
    ),
    AchievementDef(
      id: 'games_imported',
      title: 'Evidence Driven',
      description: 'Import 10+ games from Chess.com, Lichess, or PGN.',
      iconName: 'download',
    ),
    AchievementDef(
      id: 'first_analysis',
      title: 'Under the Microscope',
      description: 'Run local Stockfish analysis on a game.',
      iconName: 'analytics',
    ),
    AchievementDef(
      id: 'streak_7',
      title: 'Seven-Day Habit',
      description: 'Train on 7 consecutive days.',
      iconName: 'local_fire_department',
    ),
  ];

  Future<void> logActivity({
    required String activityType,
    String? referenceId,
    int durationSeconds = 60,
  }) async {
    final now = DateTime.now();
    await _db.insert('training_logs', {
      'activity_type': activityType,
      'reference_id': referenceId,
      'duration_seconds': durationSeconds,
      'completed_at': now.millisecondsSinceEpoch,
      'day_key': Formatters.dayKey(now),
    });
  }

  Future<void> checkAndUnlockAchievements({
    required int totalPuzzleAttempts,
    required int solvedPuzzles,
    required int completedLessons,
    required int importedGames,
    required int analyzedGames,
    required int streakDays,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    Future<void> unlock(String id) => _db.insert('achievements', {
      'id': id,
      'unlocked_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);

    if (solvedPuzzles >= 1) await unlock('first_puzzle');
    if (totalPuzzleAttempts >= 25) await unlock('puzzle_25');
    if (completedLessons >= 1) await unlock('first_lesson');
    if (completedLessons >= 5) await unlock('level_clear');
    if (importedGames >= 10) await unlock('games_imported');
    if (analyzedGames >= 1) await unlock('first_analysis');
    if (streakDays >= 7) await unlock('streak_7');
  }

  Future<ProgressSnapshot> getSnapshot() async {
    final now = DateTime.now();
    final todayKey = Formatters.dayKey(now);
    final since84 = now
        .subtract(const Duration(days: 84))
        .millisecondsSinceEpoch;

    final logs = await _db.query(
      'training_logs',
      where: 'completed_at >= ?',
      whereArgs: [since84],
      orderBy: 'completed_at DESC',
    );
    final allDaysRows = await _db.rawQuery(
      'SELECT DISTINCT day_key FROM training_logs ORDER BY day_key DESC',
    );
    final achRows = await _db.query('achievements');

    final heatmap = <String, int>{};
    final daySeconds = <String, int>{};
    final dayByType = <String, Map<String, int>>{};
    var todaySeconds = 0;
    var weekCount = 0;
    final weekCutoff = now
        .subtract(const Duration(days: 7))
        .millisecondsSinceEpoch;

    for (final row in logs) {
      final dk = row['day_key']! as String;
      final type = (row['activity_type'] as String?) ?? 'training';
      final secs = (row['duration_seconds'] as int?) ?? 0;
      heatmap[dk] = (heatmap[dk] ?? 0) + 1;
      daySeconds[dk] = (daySeconds[dk] ?? 0) + secs;
      final types = dayByType.putIfAbsent(dk, () => <String, int>{});
      types[type] = (types[type] ?? 0) + 1;
      if (dk == todayKey) {
        todaySeconds += secs;
      }
      if ((row['completed_at']! as int) >= weekCutoff) {
        weekCount += 1;
      }
    }

    final daySummaries = <String, DayActivitySummary>{
      for (final entry in heatmap.entries)
        entry.key: DayActivitySummary(
          totalCount: entry.value,
          totalSeconds: daySeconds[entry.key] ?? 0,
          byType: Map.unmodifiable(dayByType[entry.key] ?? const {}),
        ),
    };

    final distinctDays = allDaysRows
        .map((r) => r['day_key']! as String)
        .toSet();
    final (curStreak, longStreak) = _computeStreaks(distinctDays, now);

    return ProgressSnapshot(
      currentStreakDays: curStreak,
      longestStreakDays: longStreak,
      todayMinutes: todaySeconds <= 0 ? 0 : (todaySeconds / 60).ceil(),
      weeklyActivities: weekCount,
      heatmapCounts: heatmap,
      daySummaries: daySummaries,
      unlockedAchievements: achRows.map((r) => r['id']! as String).toSet(),
    );
  }

  static (int, int) _computeStreaks(Set<String> dayKeys, DateTime now) {
    if (dayKeys.isEmpty) return (0, 0);
    // Current streak counts backwards from today (or yesterday if not trained yet today)
    var cur = 0;
    var cursor = DateTime(now.year, now.month, now.day);
    if (!dayKeys.contains(Formatters.dayKey(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    while (dayKeys.contains(Formatters.dayKey(cursor))) {
      cur += 1;
      cursor = cursor.subtract(const Duration(days: 1));
    }

    final sorted = dayKeys.toList()..sort();
    var longest = 1;
    var run = 1;
    for (var i = 1; i < sorted.length; i++) {
      final prev = DateTime.parse(sorted[i - 1]);
      final curr = DateTime.parse(sorted[i]);
      if (curr.difference(prev).inDays == 1) {
        run += 1;
        if (run > longest) longest = run;
      } else {
        run = 1;
      }
    }
    return (cur, longest);
  }

  /// Returns IDs of Coach tasks checked off today (`coach_task_completions`).
  Future<Set<String>> getCompletedCoachTaskIds({DateTime? date}) async {
    final dk = Formatters.dayKey(date ?? DateTime.now());
    final rows = await _db.query(
      'coach_task_completions',
      columns: ['task_id'],
      where: 'day_key = ?',
      whereArgs: [dk],
    );
    return rows.map((r) => r['task_id']! as String).toSet();
  }

  /// Toggles completion state for a Coach task on [date] and logs real activity on check.
  Future<bool> toggleCoachTaskCompleted(
    String taskId, {
    int durationMinutes = 5,
    DateTime? date,
  }) async {
    final now = date ?? DateTime.now();
    final dk = Formatters.dayKey(now);
    final existing = await _db.query(
      'coach_task_completions',
      where: 'day_key = ? AND task_id = ?',
      whereArgs: [dk, taskId],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      await _db.delete(
        'coach_task_completions',
        where: 'day_key = ? AND task_id = ?',
        whereArgs: [dk, taskId],
      );
      return false;
    }
    await _db.insert('coach_task_completions', {
      'day_key': dk,
      'task_id': taskId,
      'completed_at': now.millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await logActivity(
      activityType: 'coach_task',
      referenceId: taskId,
      durationSeconds: durationMinutes.clamp(1, 60) * 60,
    );
    return true;
  }
}
