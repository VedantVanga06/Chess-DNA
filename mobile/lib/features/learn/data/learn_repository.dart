import 'package:sqflite/sqflite.dart';

import '../../../core/db/app_database.dart';

class LessonProgressRecord {
  const LessonProgressRecord({
    required this.lessonId,
    required this.status,
    required this.completedSteps,
    required this.totalSteps,
    required this.quizScore,
    required this.quizTotal,
    required this.lastPositionIndex,
    this.completedAt,
    required this.updatedAt,
  });

  final String lessonId;
  final String status; // 'not_started' | 'in_progress' | 'completed'
  final int completedSteps;
  final int totalSteps;
  final int quizScore;
  final int quizTotal;
  final int lastPositionIndex;
  final DateTime? completedAt;
  final DateTime updatedAt;

  bool get isCompleted => status == 'completed';

  factory LessonProgressRecord.fromDbMap(Map<String, Object?> m) =>
      LessonProgressRecord(
        lessonId: m['lesson_id']! as String,
        status: m['status']! as String,
        completedSteps: (m['completed_steps'] as int?) ?? 0,
        totalSteps: (m['total_steps'] as int?) ?? 1,
        quizScore: (m['quiz_score'] as int?) ?? 0,
        quizTotal: (m['quiz_total'] as int?) ?? 0,
        lastPositionIndex: (m['last_position_index'] as int?) ?? 0,
        completedAt: m['completed_at'] != null
            ? DateTime.fromMillisecondsSinceEpoch(m['completed_at']! as int)
            : null,
        updatedAt: DateTime.fromMillisecondsSinceEpoch(m['updated_at']! as int),
      );
}

class LearnRepository {
  LearnRepository(this._appDb);
  final AppDatabase _appDb;
  Database get _db => _appDb.raw;

  Future<Map<String, LessonProgressRecord>> getAllProgress() async {
    final rows = await _db.query('lesson_progress', orderBy: 'updated_at DESC');
    return {
      for (final r in rows)
        r['lesson_id']! as String: LessonProgressRecord.fromDbMap(r),
    };
  }

  Future<void> saveStepProgress({
    required String lessonId,
    required int stepIndex,
    required int totalSteps,
    bool completed = false,
    int quizScore = 0,
    int quizTotal = 0,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final existing = await _db.query(
      'lesson_progress',
      where: 'lesson_id = ?',
      whereArgs: [lessonId],
      limit: 1,
    );
    final prevSteps = existing.isNotEmpty
        ? (existing.first['completed_steps']! as int)
        : 0;
    final wasCompleted =
        existing.isNotEmpty && existing.first['status'] == 'completed';
    final isNowCompleted = completed || wasCompleted;
    final newCompletedSteps = isNowCompleted
        ? totalSteps
        : (stepIndex + 1 > prevSteps ? stepIndex + 1 : prevSteps);

    await _db.insert('lesson_progress', {
      'lesson_id': lessonId,
      'status': isNowCompleted ? 'completed' : 'in_progress',
      'completed_steps': newCompletedSteps,
      'total_steps': totalSteps,
      'quiz_score': quizScore > 0
          ? quizScore
          : (existing.isNotEmpty ? existing.first['quiz_score'] : 0),
      'quiz_total': quizTotal > 0
          ? quizTotal
          : (existing.isNotEmpty ? existing.first['quiz_total'] : 0),
      'last_position_index': stepIndex,
      'completed_at': isNowCompleted
          ? (existing.isNotEmpty && existing.first['completed_at'] != null
                ? existing.first['completed_at']
                : now)
          : null,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
