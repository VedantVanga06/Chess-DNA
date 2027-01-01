import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../../core/db/app_database.dart';
import '../../../core/network/api_client.dart';
import 'settings_repository.dart';

/// Full local JSON backup & transactional restore preserving user data across reinstalls
/// (for example when upgrading from a debug-signed build to a release keystore).
class BackupService {
  BackupService(this._appDb, this._settingsRepo);

  static const int formatVersion = 1;
  static const int maxBackupBytes = 40 * 1024 * 1024; // 40 MB safety cap

  final AppDatabase _appDb;
  final SettingsRepository _settingsRepo;
  Database get _db => _appDb.raw;

  Future<String> exportBackupJson() async {
    final s = _settingsRepo.load();
    final profiles = await _db.query('profiles');
    final games = await _db.query('games');
    final analyses = await _db.query('game_analyses');
    final personalPuzzles = await _db.query(
      'puzzles',
      where: "source = 'personal' OR source = 'lichess_daily'",
    );
    final puzzleProgress = await _db.query('puzzle_progress');
    final puzzleAttempts = await _db.query('puzzle_attempts');
    final lessonProgress = await _db.query('lesson_progress');
    final trainingLogs = await _db.query('training_logs');
    final ratingSnapshots = await _db.query('rating_snapshots');
    final achievements = await _db.query('achievements');
    final coachCompletions = await _db.query('coach_task_completions');

    final payload = {
      'app': 'Chess DNA',
      'formatVersion': formatVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'settings': {
        'playerDisplayName': s.playerDisplayName,
        'themeMode': s.themeMode.name,
        'boardTheme': s.boardTheme.name,
        'pieceSetName': s.pieceSetName,
        'soundEnabled': s.soundEnabled,
        'hapticsEnabled': s.hapticsEnabled,
        'dailyMinutes': s.dailyMinutes,
        'coachGoal': s.coachGoal.name,
        'puzzleRating': s.puzzleRating,
        'analysisMode': s.analysisMode.name,
        'reminderEnabled': s.reminderEnabled,
        'reminderHour': s.reminderHour,
      },
      'tables': {
        'profiles': profiles,
        'games': games,
        'game_analyses': analyses,
        'puzzles': personalPuzzles,
        'puzzle_progress': puzzleProgress,
        'puzzle_attempts': puzzleAttempts,
        'lesson_progress': lessonProgress,
        'training_logs': trainingLogs,
        'rating_snapshots': ratingSnapshots,
        'achievements': achievements,
        'coach_task_completions': coachCompletions,
      },
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<({int games, int analyses, int lessons, int attempts})>
  restoreBackupJson(String jsonStr) async {
    if (jsonStr.length > maxBackupBytes) {
      throw const AppException(
        'Backup file exceeds the 40 MB safety limit.',
        code: 'backup_too_large',
      );
    }
    final dynamic decoded;
    try {
      decoded = jsonDecode(jsonStr);
    } catch (_) {
      throw const AppException(
        'Invalid backup file (could not read saved data).',
        code: 'backup_invalid',
      );
    }
    if (decoded is! Map<String, dynamic> ||
        decoded['app'] != 'Chess DNA' ||
        decoded['tables'] is! Map<String, dynamic>) {
      throw const AppException(
        'This file is not a valid Chess DNA backup.',
        code: 'backup_invalid',
      );
    }

    final tables = decoded['tables'] as Map<String, dynamic>;
    var gamesCount = 0;
    var analysesCount = 0;
    var lessonsCount = 0;
    var attemptsCount = 0;

    List<Map<String, Object?>> rowsFor(String key) {
      final raw = tables[key];
      if (raw is! List) return const [];
      return raw
          .whereType<Map<dynamic, dynamic>>()
          .map((m) => m.map((k, v) => MapEntry(k.toString(), v as Object?)))
          .toList(growable: false);
    }

    await _db.transaction((txn) async {
      for (final r in rowsFor('profiles')) {
        await txn.insert(
          'profiles',
          r,
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      for (final r in rowsFor('games')) {
        final id = await txn.insert(
          'games',
          r,
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        if (id > 0) gamesCount += 1;
      }
      for (final r in rowsFor('game_analyses')) {
        final id = await txn.insert(
          'game_analyses',
          r,
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        if (id > 0) analysesCount += 1;
      }
      for (final r in rowsFor('puzzles')) {
        await txn.insert(
          'puzzles',
          r,
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      for (final r in rowsFor('puzzle_progress')) {
        await txn.insert(
          'puzzle_progress',
          r,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      for (final r in rowsFor('puzzle_attempts')) {
        final puzzleId = r['puzzle_id'];
        final attemptedAt = r['attempted_at'];
        final existing = (puzzleId != null && attemptedAt != null)
            ? await txn.query(
                'puzzle_attempts',
                columns: ['id'],
                where: 'puzzle_id = ? AND attempted_at = ?',
                whereArgs: [puzzleId, attemptedAt],
                limit: 1,
              )
            : const [];
        if (existing.isEmpty) {
          final copy = Map<String, Object?>.from(r)..remove('id');
          await txn.insert('puzzle_attempts', copy);
          attemptsCount += 1;
        }
      }
      for (final r in rowsFor('lesson_progress')) {
        await txn.insert(
          'lesson_progress',
          r,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        lessonsCount += 1;
      }
      for (final r in rowsFor('training_logs')) {
        final activityType = r['activity_type'];
        final completedAt = r['completed_at'];
        final dayKey = r['day_key'];
        final existing = (activityType != null &&
                completedAt != null &&
                dayKey != null)
            ? await txn.query(
                'training_logs',
                columns: ['id'],
                where:
                    'activity_type = ? AND completed_at = ? AND day_key = ?',
                whereArgs: [activityType, completedAt, dayKey],
                limit: 1,
              )
            : const [];
        if (existing.isEmpty) {
          final copy = Map<String, Object?>.from(r)..remove('id');
          await txn.insert('training_logs', copy);
        }
      }
      for (final r in rowsFor('rating_snapshots')) {
        final platform = r['platform'];
        final speed = r['speed'];
        final recordedAt = r['recorded_at'];
        final existing = (platform != null &&
                speed != null &&
                recordedAt != null)
            ? await txn.query(
                'rating_snapshots',
                columns: ['id'],
                where: 'platform = ? AND speed = ? AND recorded_at = ?',
                whereArgs: [platform, speed, recordedAt],
                limit: 1,
              )
            : const [];
        if (existing.isEmpty) {
          final copy = Map<String, Object?>.from(r)..remove('id');
          await txn.insert(
            'rating_snapshots',
            copy,
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
      }
      for (final r in rowsFor('achievements')) {
        await txn.insert(
          'achievements',
          r,
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      for (final r in rowsFor('coach_task_completions')) {
        await txn.insert(
          'coach_task_completions',
          r,
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    });

    final settingsMap = decoded['settings'];
    if (settingsMap is Map<String, dynamic>) {
      final cur = _settingsRepo.load();
      await _settingsRepo.save(
        cur.copyWith(
          playerDisplayName:
              settingsMap['playerDisplayName']?.toString() ??
              cur.playerDisplayName,
          dailyMinutes:
              (settingsMap['dailyMinutes'] as num?)?.toInt() ??
              cur.dailyMinutes,
          puzzleRating:
              (settingsMap['puzzleRating'] as num?)?.toInt() ??
              cur.puzzleRating,
          soundEnabled:
              settingsMap['soundEnabled'] is bool
                  ? settingsMap['soundEnabled'] as bool
                  : cur.soundEnabled,
          hapticsEnabled:
              settingsMap['hapticsEnabled'] is bool
                  ? settingsMap['hapticsEnabled'] as bool
                  : cur.hapticsEnabled,
          reminderEnabled:
              settingsMap['reminderEnabled'] is bool
                  ? settingsMap['reminderEnabled'] as bool
                  : cur.reminderEnabled,
          reminderHour:
              (settingsMap['reminderHour'] as num?)?.toInt() ??
              cur.reminderHour,
          pieceSetName:
              settingsMap['pieceSetName']?.toString() ?? cur.pieceSetName,
        ),
      );
    }

    return (
      games: gamesCount,
      analyses: analysesCount,
      lessons: lessonsCount,
      attempts: attemptsCount,
    );
  }
}
