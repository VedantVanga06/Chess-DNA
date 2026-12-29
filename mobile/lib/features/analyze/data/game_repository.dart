import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/app_database.dart';
import '../../../core/engine/engine_models.dart';
import '../../../core/models/domain_models.dart';

/// SQLite-backed repository for profiles, imported games, analyses, and rating points.
class GameRepository {
  GameRepository(this._appDb);

  final AppDatabase _appDb;
  Database get _db => _appDb.raw;
  static const _uuid = Uuid();

  Future<List<PlayerProfile>> getProfiles() async {
    final rows = await _db.query('profiles', orderBy: 'created_at DESC');
    return rows.map(PlayerProfile.fromDbMap).toList(growable: false);
  }

  Future<PlayerProfile> upsertProfile({
    required String platform,
    required String username,
    String? displayName,
    int? latestRating,
    DateTime? lastSyncedAt,
  }) async {
    final cleanUser = username.trim().toLowerCase();
    final existing = await _db.query(
      'profiles',
      where: 'platform = ? AND username = ?',
      whereArgs: [platform, cleanUser],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      final current = PlayerProfile.fromDbMap(existing.first);
      final updated = PlayerProfile(
        id: current.id,
        platform: platform,
        username: cleanUser,
        displayName: displayName ?? current.displayName,
        latestRating: latestRating ?? current.latestRating,
        lastSyncedAt: lastSyncedAt ?? current.lastSyncedAt,
        createdAt: current.createdAt,
      );
      await _db.update(
        'profiles',
        updated.toDbMap(),
        where: 'id = ?',
        whereArgs: [current.id],
      );
      return updated;
    }

    final created = PlayerProfile(
      id: _uuid.v4(),
      platform: platform,
      username: cleanUser,
      displayName: displayName ?? username.trim(),
      latestRating: latestRating,
      lastSyncedAt: lastSyncedAt,
      createdAt: DateTime.now(),
    );
    await _db.insert('profiles', created.toDbMap());
    return created;
  }

  Future<void> deleteProfile(String profileId) async {
    await _db.transaction((txn) async {
      await txn.delete(
        'games',
        where: 'profile_id = ?',
        whereArgs: [profileId],
      );
      await txn.delete(
        'sync_checkpoints',
        where: 'profile_id = ?',
        whereArgs: [profileId],
      );
      await txn.delete('profiles', where: 'id = ?', whereArgs: [profileId]);
    });
  }

  Future<Set<String>> getCompletedSyncMonths(String profileId) async {
    final rows = await _db.query(
      'sync_checkpoints',
      columns: ['archive_key'],
      where: 'profile_id = ? AND is_complete = 1',
      whereArgs: [profileId],
    );
    return rows.map((r) => r['archive_key']! as String).toSet();
  }

  Future<void> markSyncMonths(String profileId, List<String> keys) async {
    if (keys.isEmpty) return;
    final batch = _db.batch();
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final k in keys) {
      batch.insert('sync_checkpoints', {
        'profile_id': profileId,
        'archive_key': k,
        'fetched_at': now,
        'game_count': 0,
        'is_complete': 1,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  /// Inserts games transactionally with duplicate ignoring; returns count of newly added games.
  Future<int> insertGames(List<GameRecord> games) async {
    if (games.isEmpty) return 0;
    var inserted = 0;
    await _db.transaction((txn) async {
      for (final g in games) {
        final rowId = await txn.insert(
          'games',
          g.toDbMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        if (rowId > 0) {
          inserted += 1;
          final rating = g.playerRating;
          if (rating != null && g.rated) {
            await txn.insert('rating_snapshots', {
              'profile_id': g.profileId,
              'platform': g.platform,
              'speed': g.speed,
              'rating': rating,
              'recorded_at': g.playedAt.millisecondsSinceEpoch,
              'game_id': g.id,
            }, conflictAlgorithm: ConflictAlgorithm.ignore);
          }
        }
      }
    });
    return inserted;
  }

  Future<List<GameRecord>> getGames({
    String? profileId,
    String? speed,
    String? color,
    String? result,
    bool? ratedOnly,
    DateTime? since,
    int limit = 2000,
  }) async {
    final clauses = <String>[];
    final args = <Object?>[];
    if (profileId != null) {
      clauses.add('profile_id = ?');
      args.add(profileId);
    }
    if (speed != null && speed != 'all') {
      clauses.add('speed = ?');
      args.add(speed);
    }
    if (color != null && color != 'all') {
      clauses.add('player_color = ?');
      args.add(color);
    }
    if (result != null && result != 'all') {
      clauses.add('result = ?');
      args.add(result);
    }
    if (ratedOnly == true) {
      clauses.add('rated = 1');
    }
    if (since != null) {
      clauses.add('played_at >= ?');
      args.add(since.millisecondsSinceEpoch);
    }
    final rows = await _db.query(
      'games',
      where: clauses.isEmpty ? null : clauses.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'played_at DESC',
      limit: limit,
    );
    return rows.map(GameRecord.fromDbMap).toList(growable: false);
  }

  Future<GameRecord?> getGameById(String gameId) async {
    final rows = await _db.query(
      'games',
      where: 'id = ?',
      whereArgs: [gameId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return GameRecord.fromDbMap(rows.first);
  }

  Future<void> saveGameAnalysis(
    GameAnalysisResult result, {
    required String playerColor,
  }) async {
    final playerAcc = playerColor == 'white'
        ? result.whiteAccuracy
        : result.blackAccuracy;
    final oppAcc = playerColor == 'white'
        ? result.blackAccuracy
        : result.whiteAccuracy;
    await _db.transaction((txn) async {
      await txn.delete(
        'game_analyses',
        where: 'game_id = ?',
        whereArgs: [result.gameId],
      );
      final batch = txn.batch();
      for (final ply in result.plies) {
        batch.insert(
          'game_analyses',
          ply.toDbMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
      await txn.update(
        'games',
        {
          'analysis_depth': result.depth,
          'analysis_mode': result.mode.name,
          'player_accuracy': playerAcc,
          'opponent_accuracy': oppAcc,
        },
        where: 'id = ?',
        whereArgs: [result.gameId],
      );
    });
  }

  Future<List<AnalyzedPly>> getGameAnalysis(String gameId) async {
    final rows = await _db.query(
      'game_analyses',
      where: 'game_id = ?',
      whereArgs: [gameId],
      orderBy: 'ply ASC',
    );
    return rows.map(AnalyzedPly.fromDbMap).toList(growable: false);
  }

  Future<List<AnalyzedPly>> getAllAnalyzedPlies({int limit = 6000}) async {
    final rows = await _db.query('game_analyses', limit: limit);
    return rows.map(AnalyzedPly.fromDbMap).toList(growable: false);
  }

  /// Creates a personal practice puzzle directly from an analyzed mistake/blunder.
  Future<PuzzleRecord> createPersonalPuzzle({
    required GameRecord game,
    required String fenBeforeMove,
    required String bestMoveUci,
    required int ply,
    required String explanation,
    String theme = 'personal_blunder',
  }) async {
    final id = 'personal_${game.id}_$ply';
    final record = PuzzleRecord(
      id: id,
      source: 'personal',
      fen: fenBeforeMove,
      solutionUci: [bestMoveUci],
      rating: game.playerRating ?? 1300,
      themes: [theme, 'mistake_review'],
      explanation: explanation,
      difficulty: difficultyForRating(game.playerRating ?? 1300),
      sourceGameId: game.id,
      sourcePly: ply,
    );
    await _db.insert(
      'puzzles',
      record.toDbMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return record;
  }

  Future<int> getGameCount() async {
    final res = await _db.rawQuery('SELECT COUNT(*) AS c FROM games');
    return Sqflite.firstIntValue(res) ?? 0;
  }

  Future<int> getAnalyzedGameCount() async {
    final res = await _db.rawQuery(
      'SELECT COUNT(*) AS c FROM games WHERE analysis_depth IS NOT NULL AND analysis_depth > 0',
    );
    return Sqflite.firstIntValue(res) ?? 0;
  }
}
