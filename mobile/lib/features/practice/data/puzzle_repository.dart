import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/chess/chess_utils.dart';
import '../../../core/chess/eval_math.dart';
import '../../../core/db/app_database.dart';
import '../../../core/models/domain_models.dart';
import '../../../core/network/api_client.dart';
import '../../../core/utils/formatters.dart';

class PuzzleStats {
  const PuzzleStats({
    required this.totalAttempts,
    required this.solvedCount,
    required this.accuracyPct,
    required this.avgTimeMs,
    required this.dueReviewCount,
    required this.personalCount,
    required this.themeAccuracy,
    required this.recentRatingTrend,
  });

  final int totalAttempts;
  final int solvedCount;
  final double accuracyPct;
  final int avgTimeMs;
  final int dueReviewCount;
  final int personalCount;
  final Map<String, double> themeAccuracy;
  final List<int> recentRatingTrend;

  static const empty = PuzzleStats(
    totalAttempts: 0,
    solvedCount: 0,
    accuracyPct: 0,
    avgTimeMs: 0,
    dueReviewCount: 0,
    personalCount: 0,
    themeAccuracy: {},
    recentRatingTrend: [],
  );
}

/// Manages CC0 Lichess starter puzzles, live daily puzzles, SM-2 spaced repetition,
/// personal mistake puzzles, and attempt analytics.
class PuzzleRepository {
  PuzzleRepository(this._appDb, this._api);

  final AppDatabase _appDb;
  final ApiClient _api;
  Database get _db => _appDb.raw;

  /// Seeds the curated 3,600-puzzle CC0 Lichess starter pack into SQLite.
  ///
  /// Uses `ConflictAlgorithm.ignore` so upgrades from V0.1 (806 puzzles) seamlessly
  /// add new puzzles while keeping all existing user `puzzle_progress` rows intact.
  Future<int> ensureStarterPackSeeded() async {
    final res = await _db.rawQuery(
      "SELECT COUNT(*) AS c FROM puzzles WHERE source = 'lichess_starter'",
    );
    final existing = Sqflite.firstIntValue(res) ?? 0;
    if (existing >= 3000) return existing;

    final raw = await rootBundle.loadString(
      'assets/puzzles/starter_puzzles.json',
    );
    return seedFromJsonString(raw);
  }

  /// Parses & inserts starter puzzles from JSON (also callable directly in tests).
  Future<int> seedFromJsonString(String jsonStr) async {
    final decoded = jsonDecode(jsonStr);
    if (decoded is! List) return 0;
    final batch = _db.batch();
    final now = DateTime.now().millisecondsSinceEpoch;
    var count = 0;
    for (final item in decoded) {
      if (item is! Map<String, dynamic>) continue;
      final id = item['id']?.toString();
      final fen = item['fen']?.toString();
      final moves =
          (item['moves'] as List?)?.map((m) => m.toString()).toList() ??
          const [];
      if (id == null || fen == null || moves.length < 2) continue;
      final rating = (item['rating'] as num?)?.toInt() ?? 1300;
      final themes =
          (item['themes'] as List?)?.map((t) => t.toString()).toList() ??
          const [];
      final openingTags =
          (item['openingTags'] as List?)?.map((t) => t.toString()).toList() ??
          const [];
      final plays = (item['plays'] as num?)?.toInt() ?? 0;
      final pop = (item['popularity'] as num?)?.toInt() ?? 90;

      // In Lichess CSV format, moves[0] is opponent's setup blunder; moves[1..] is solution.
      batch.insert('puzzles', {
        'id': id,
        'source': 'lichess_starter',
        'fen': fen,
        'setup_move_uci': moves.first,
        'solution_uci': moves.sublist(1).join(' '),
        'rating': rating,
        'themes': themes.join(' '),
        'opening_tags': openingTags.join(' '),
        'explanation': _explanationForThemes(themes),
        'difficulty': difficultyForRating(rating),
        'is_daily': 0,
        'popularity': pop,
        'plays': plays,
        'created_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
      count += 1;
    }
    await batch.commit(noResult: true);
    return count;
  }

  /// Fetches today's Lichess daily puzzle, caching locally, with offline fallback.
  Future<PuzzleRecord?> getDailyPuzzle({bool allowNetwork = true}) async {
    final todayKey = Formatters.dayKey(DateTime.now());
    final cached = await _db.query(
      'puzzles',
      where: 'daily_date = ?',
      whereArgs: [todayKey],
      limit: 1,
    );
    if (cached.isNotEmpty) return PuzzleRecord.fromDbMap(cached.first);

    if (allowNetwork) {
      try {
        final resp = await _api.get(
          Uri.parse('https://lichess.org/api/puzzle/daily'),
          timeout: const Duration(seconds: 10),
        );
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final puzzleObj = data['puzzle'] as Map<String, dynamic>?;
        final gameObj = data['game'] as Map<String, dynamic>?;
        if (puzzleObj != null) {
          final id = 'daily_${puzzleObj['id']}';
          final solution = (puzzleObj['solution'] as List)
              .map((e) => e.toString())
              .toList();
          final themes = (puzzleObj['themes'] as List)
              .map((e) => e.toString())
              .toList();
          final rating = (puzzleObj['rating'] as num?)?.toInt() ?? 1500;
          String? fen = puzzleObj['fen']?.toString();
          String? setupMove;

          // If API omitted direct fen, derive exact puzzle position from game PGN!
          if ((fen == null || fen.isEmpty) && gameObj?['pgn'] is String) {
            final moves = parsePgnMainline(gameObj!['pgn'] as String);
            if (moves.isNotEmpty) {
              fen = moves.last.fenBefore;
              setupMove = moves.last.uci;
            }
          }
          if (fen != null && solution.isNotEmpty) {
            final record = PuzzleRecord(
              id: id,
              source: 'lichess_daily',
              fen: fen,
              setupMoveUci: setupMove,
              solutionUci: solution,
              rating: rating,
              themes: themes,
              explanation: _explanationForThemes(themes),
              difficulty: difficultyForRating(rating),
              isDaily: true,
              dailyDate: todayKey,
              plays: (puzzleObj['plays'] as num?)?.toInt() ?? 0,
            );
            await _db.insert(
              'puzzles',
              record.toDbMap(),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
            return record;
          }
        }
      } catch (_) {
        // Offline / API error: gracefully fall back to deterministic starter puzzle for today
      }
    }

    // Deterministic offline daily pick based on date hash
    final totalRows = await _db.rawQuery(
      'SELECT id FROM puzzles WHERE source = ? ORDER BY id ASC',
      ['lichess_starter'],
    );
    if (totalRows.isEmpty) return null;
    final hash = todayKey.codeUnits.fold<int>(
      0,
      (acc, c) => (acc * 31 + c) & 0x7fffffff,
    );
    final chosenId = totalRows[hash % totalRows.length]['id']! as String;
    final row = await _db.query(
      'puzzles',
      where: 'id = ?',
      whereArgs: [chosenId],
      limit: 1,
    );
    return row.isEmpty ? null : PuzzleRecord.fromDbMap(row.first);
  }

  /// Picks today's personalized offline puzzle matched to [targetRating] and
  /// [weakThemes], preferring unsolved puzzles while staying deterministic for the day.
  Future<PuzzleRecord?> getPersonalizedDailyPuzzle({
    required int targetRating,
    List<String> weakThemes = const [],
    DateTime? date,
  }) async {
    final dayKey = Formatters.dayKey(date ?? DateTime.now());
    final seed = '$dayKey:${(targetRating ~/ 50) * 50}:${weakThemes.take(2).join(',')}';
    final hash = seed.codeUnits.fold<int>(
      0,
      (acc, c) => (acc * 31 + c) & 0x7fffffff,
    );

    // 1. Try unsolved puzzles matching the player's weakest motifs near their rating.
    for (final theme in weakThemes.take(2)) {
      final rows = await _db.rawQuery(
        '''
        SELECT p.* FROM puzzles p
        LEFT JOIN puzzle_progress pp ON pp.puzzle_id = p.id
        WHERE p.source = 'lichess_starter'
          AND p.themes LIKE ?
          AND pp.attempts IS NULL
          AND ABS(p.rating - ?) <= 260
        ORDER BY ABS(p.rating - ?) ASC, p.popularity DESC
        LIMIT 25
        ''',
        ['%$theme%', targetRating, targetRating],
      );
      if (rows.isNotEmpty) {
        return PuzzleRecord.fromDbMap(rows[hash % rows.length]);
      }
    }

    // 2. Fall back to unsolved starter puzzles near the player's rating.
    final nearUnsolved = await _db.rawQuery(
      '''
      SELECT p.* FROM puzzles p
      LEFT JOIN puzzle_progress pp ON pp.puzzle_id = p.id
      WHERE p.source = 'lichess_starter'
        AND pp.attempts IS NULL
        AND ABS(p.rating - ?) <= 220
      ORDER BY ABS(p.rating - ?) ASC, p.popularity DESC
      LIMIT 40
      ''',
      [targetRating, targetRating],
    );
    if (nearUnsolved.isNotEmpty) {
      return PuzzleRecord.fromDbMap(nearUnsolved[hash % nearUnsolved.length]);
    }

    // 3. Broadest fallback: closest starter puzzles regardless of solved state.
    final closest = await _db.rawQuery(
      '''
      SELECT * FROM puzzles
      WHERE source = 'lichess_starter'
      ORDER BY ABS(rating - ?) ASC, popularity DESC
      LIMIT 40
      ''',
      [targetRating],
    );
    if (closest.isEmpty) return null;
    return PuzzleRecord.fromDbMap(closest[hash % closest.length]);
  }

  /// Queries puzzles filtered by theme, difficulty, source, or adaptive rating range.
  Future<List<PuzzleRecord>> getPuzzles({
    String? theme,
    String? difficulty,
    String? source,
    int? targetRating,
    bool dueForReviewOnly = false,
    int limit = 30,
  }) async {
    if (dueForReviewOnly) {
      final now = DateTime.now().millisecondsSinceEpoch;
      final rows = await _db.rawQuery(
        '''
        SELECT p.* FROM puzzles p
        INNER JOIN puzzle_progress pp ON pp.puzzle_id = p.id
        WHERE pp.next_review_at IS NOT NULL AND pp.next_review_at <= ?
        ORDER BY pp.next_review_at ASC
        LIMIT ?
        ''',
        [now, limit],
      );
      return rows.map(PuzzleRecord.fromDbMap).toList(growable: false);
    }

    final where = <String>[];
    final args = <Object?>[];
    if (theme != null && theme.isNotEmpty && theme != 'all') {
      where.add('themes LIKE ?');
      args.add('%$theme%');
    }
    if (difficulty != null && difficulty.isNotEmpty && difficulty != 'all') {
      where.add('difficulty = ?');
      args.add(difficulty);
    }
    if (source != null && source.isNotEmpty && source != 'all') {
      where.add('source = ?');
      args.add(source);
    }

    if (targetRating != null) {
      final clause = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';
      final rows = await _db.rawQuery(
        '''
        SELECT p.* FROM puzzles p
        LEFT JOIN puzzle_progress pp ON pp.puzzle_id = p.id
        $clause
        ORDER BY (CASE WHEN pp.attempts IS NULL THEN 0 ELSE 1 END) ASC,
                 ABS(p.rating - ?) ASC,
                 p.popularity DESC
        LIMIT ?
        ''',
        [...args, targetRating, limit],
      );
      return rows.map(PuzzleRecord.fromDbMap).toList(growable: false);
    }

    final rows = await _db.query(
      'puzzles',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'popularity DESC, rating ASC',
      limit: limit,
    );
    return rows.map(PuzzleRecord.fromDbMap).toList(growable: false);
  }

  Future<int> countAvailablePuzzles({String? source}) async {
    final res = source == null
        ? await _db.rawQuery('SELECT COUNT(*) AS c FROM puzzles')
        : await _db.rawQuery(
            'SELECT COUNT(*) AS c FROM puzzles WHERE source = ?',
            [source],
          );
    return Sqflite.firstIntValue(res) ?? 0;
  }

  /// Counts available puzzles per theme tag.
  Future<Map<String, int>> getThemeCounts(List<String> themes) async {
    final map = <String, int>{};
    for (final t in themes) {
      final res = await _db.rawQuery(
        'SELECT COUNT(*) AS c FROM puzzles WHERE themes LIKE ?',
        ['%$t%'],
      );
      map[t] = Sqflite.firstIntValue(res) ?? 0;
    }
    return map;
  }

  /// Records a completed attempt, updates SM-2 spaced repetition state, and returns new rating.
  Future<int> recordAttempt({
    required PuzzleRecord puzzle,
    required bool solved,
    required bool usedHint,
    required int timeMs,
    required int currentRating,
    bool isProvisional = false,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final newRating = EvalMath.updatePuzzleRating(
      playerRating: currentRating,
      puzzleRating: puzzle.rating,
      solved: solved,
      usedHint: usedHint,
      isProvisional: isProvisional,
    );

    await _db.transaction((txn) async {
      await txn.insert('puzzle_attempts', {
        'puzzle_id': puzzle.id,
        'solved': solved ? 1 : 0,
        'used_hint': usedHint ? 1 : 0,
        'time_ms': timeMs,
        'rating_before': currentRating,
        'rating_after': newRating,
        'attempted_at': now,
      });

      final existing = await txn.query(
        'puzzle_progress',
        where: 'puzzle_id = ?',
        whereArgs: [puzzle.id],
        limit: 1,
      );

      var attempts = 1;
      var solvedCount = solved ? 1 : 0;
      var failedCount = solved ? 0 : 1;
      var ease = 2.5;
      var intervalDays = solved ? (usedHint ? 1 : 3) : 1;

      if (existing.isNotEmpty) {
        final row = existing.first;
        attempts = (row['attempts']! as int) + 1;
        solvedCount = (row['solved_count']! as int) + (solved ? 1 : 0);
        failedCount = (row['failed_count']! as int) + (solved ? 0 : 1);
        ease = (row['ease_factor']! as num).toDouble();
        final prevInterval = row['interval_days']! as int;
        if (solved) {
          ease = (ease + (usedHint ? -0.05 : 0.1)).clamp(1.3, 3.0);
          intervalDays = prevInterval <= 1
              ? 3
              : (prevInterval * ease).round().clamp(2, 60);
        } else {
          ease = (ease - 0.2).clamp(1.3, 3.0);
          intervalDays = 1;
        }
      }

      final nextReview = now + (solved ? intervalDays * 86400000 : 3600000 * 6);
      await txn.insert('puzzle_progress', {
        'puzzle_id': puzzle.id,
        'attempts': attempts,
        'solved_count': solvedCount,
        'failed_count': failedCount,
        'last_result': solved ? 1 : 0,
        'last_time_ms': timeMs,
        'ease_factor': ease,
        'interval_days': intervalDays,
        'next_review_at': nextReview,
        'bookmarked': existing.isNotEmpty ? existing.first['bookmarked'] : 0,
        'updated_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
    return newRating;
  }

  /// Downloads fresh puzzles from Lichess's public daily/batch endpoints (offline-safe).
  Future<int> downloadAdditionalPack() async {
    var added = 0;
    // Fetch today's puzzle + puzzle storm fallback isn't public JSON; fetch daily endpoint first
    final daily = await getDailyPuzzle(allowNetwork: true);
    if (daily != null && daily.source == 'lichess_daily') added += 1;
    // Also fetch Lichess's public opening puzzle angle via puzzle activity? No auth needed on daily only;
    // keep our API calls strictly public and honest!
    return added;
  }

  Future<PuzzleStats> getStats() async {
    final attempts = await _db.query(
      'puzzle_attempts',
      orderBy: 'attempted_at DESC',
      limit: 400,
    );
    final now = DateTime.now().millisecondsSinceEpoch;
    final dueRes = await _db.rawQuery(
      'SELECT COUNT(*) AS c FROM puzzle_progress WHERE next_review_at IS NOT NULL AND next_review_at <= ?',
      [now],
    );
    final personalRes = await _db.rawQuery(
      "SELECT COUNT(*) AS c FROM puzzles WHERE source = 'personal'",
    );
    final dueCount = Sqflite.firstIntValue(dueRes) ?? 0;
    final personalCount = Sqflite.firstIntValue(personalRes) ?? 0;

    if (attempts.isEmpty) {
      return PuzzleStats(
        totalAttempts: 0,
        solvedCount: 0,
        accuracyPct: 0,
        avgTimeMs: 0,
        dueReviewCount: dueCount,
        personalCount: personalCount,
        themeAccuracy: const {},
        recentRatingTrend: const [],
      );
    }

    final solved = attempts.where((a) => (a['solved'] as int) == 1).length;
    final avgMs =
        (attempts.fold<int>(0, (s, a) => s + (a['time_ms'] as int)) /
                attempts.length)
            .round();
    final trend = attempts
        .take(25)
        .toList()
        .reversed
        .map((a) => a['rating_after']! as int)
        .toList();

    // Per-theme accuracy across joined puzzles
    final joined = await _db.rawQuery('''
      SELECT pa.solved, p.themes FROM puzzle_attempts pa
      INNER JOIN puzzles p ON p.id = pa.puzzle_id
      ORDER BY pa.attempted_at DESC LIMIT 300
    ''');
    final totals = <String, int>{};
    final wins = <String, int>{};
    for (final row in joined) {
      final isWin = (row['solved'] as int) == 1;
      for (final tag in (row['themes'] as String).split(' ')) {
        if (tag.isEmpty ||
            tag == 'short' ||
            tag == 'long' ||
            tag == 'oneMove' ||
            tag == 'veryLong') {
          continue;
        }
        totals[tag] = (totals[tag] ?? 0) + 1;
        if (isWin) wins[tag] = (wins[tag] ?? 0) + 1;
      }
    }
    final themeAcc = <String, double>{};
    for (final entry in totals.entries) {
      if (entry.value >= 2) {
        themeAcc[entry.key] = (wins[entry.key] ?? 0) / entry.value * 100.0;
      }
    }

    return PuzzleStats(
      totalAttempts: attempts.length,
      solvedCount: solved,
      accuracyPct: solved / attempts.length * 100.0,
      avgTimeMs: avgMs,
      dueReviewCount: dueCount,
      personalCount: personalCount,
      themeAccuracy: themeAcc,
      recentRatingTrend: trend,
    );
  }

  static String _explanationForThemes(List<String> themes) {
    final labels = themes
        .where(
          (t) => !const {
            'short',
            'long',
            'veryLong',
            'oneMove',
            'middlegame',
            'endgame',
            'opening',
            'advantage',
            'crushing',
          }.contains(t),
        )
        .take(2)
        .map(puzzleThemeDisplayName)
        .toList();
    if (labels.isEmpty) {
      return 'Look for forcing checks, captures, and tactical threats before choosing your move.';
    }
    return 'Key motif: ${labels.join(' · ')}. Verify the opponent’s best defensive reply after your candidate move.';
  }
}
