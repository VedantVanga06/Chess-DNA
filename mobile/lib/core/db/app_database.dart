import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Manages the local-first SQLite database for Chess DNA.
///
/// Supports injecting a custom [DatabaseFactory] or path for deterministic
/// unit tests using `sqflite_common_ffi` and in-memory databases.
class AppDatabase {
  AppDatabase._(this._db);

  static const int schemaVersion = 2;
  static const String defaultFileName = 'chess_dna.db';

  final Database _db;
  Database get raw => _db;

  static Future<AppDatabase> open({
    DatabaseFactory? factory,
    String? path,
  }) async {
    final dbFactory = factory ?? databaseFactory;
    final dbPath =
        path ?? p.join(await dbFactory.getDatabasesPath(), defaultFileName);
    final db = await dbFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
    return AppDatabase._(db);
  }

  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE profiles (
        id TEXT PRIMARY KEY,
        platform TEXT NOT NULL,
        username TEXT NOT NULL,
        display_name TEXT NOT NULL,
        latest_rating INTEGER,
        last_synced_at INTEGER,
        created_at INTEGER NOT NULL,
        UNIQUE(platform, username)
      )
    ''');

    await db.execute('''
      CREATE TABLE games (
        id TEXT PRIMARY KEY,
        profile_id TEXT,
        platform TEXT NOT NULL,
        external_id TEXT NOT NULL,
        white_name TEXT NOT NULL,
        black_name TEXT NOT NULL,
        white_rating INTEGER,
        black_rating INTEGER,
        player_color TEXT NOT NULL,
        result TEXT NOT NULL,
        termination TEXT,
        speed TEXT NOT NULL,
        time_control TEXT,
        rated INTEGER NOT NULL DEFAULT 1,
        played_at INTEGER NOT NULL,
        ply_count INTEGER NOT NULL DEFAULT 0,
        eco TEXT,
        opening_name TEXT NOT NULL DEFAULT 'Unknown',
        opening_family TEXT NOT NULL DEFAULT 'Unknown',
        pgn TEXT,
        clocks_json TEXT,
        url TEXT,
        analysis_depth INTEGER,
        analysis_mode TEXT,
        player_accuracy REAL,
        opponent_accuracy REAL,
        provider_eval_present INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        UNIQUE(platform, external_id, profile_id),
        FOREIGN KEY (profile_id) REFERENCES profiles(id) ON DELETE SET NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_games_played_at ON games(played_at DESC)',
    );
    await db.execute('CREATE INDEX idx_games_speed ON games(speed)');
    await db.execute('CREATE INDEX idx_games_opening ON games(opening_family)');
    await db.execute('CREATE INDEX idx_games_profile ON games(profile_id)');

    await db.execute('''
      CREATE TABLE game_analyses (
        game_id TEXT NOT NULL,
        ply INTEGER NOT NULL,
        fen TEXT NOT NULL,
        played_uci TEXT NOT NULL,
        played_san TEXT NOT NULL,
        best_uci TEXT,
        best_san TEXT,
        eval_cp INTEGER,
        eval_mate INTEGER,
        best_eval_cp INTEGER,
        best_eval_mate INTEGER,
        win_pct_before REAL,
        win_pct_after REAL,
        win_pct_loss REAL,
        cp_loss INTEGER,
        classification TEXT NOT NULL,
        pv_uci TEXT,
        phase TEXT NOT NULL,
        clock_seconds REAL,
        depth INTEGER NOT NULL DEFAULT 0,
        source TEXT NOT NULL DEFAULT 'stockfish',
        explanation TEXT,
        PRIMARY KEY (game_id, ply),
        FOREIGN KEY (game_id) REFERENCES games(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE puzzles (
        id TEXT PRIMARY KEY,
        source TEXT NOT NULL,
        fen TEXT NOT NULL,
        setup_move_uci TEXT,
        solution_uci TEXT NOT NULL,
        rating INTEGER NOT NULL,
        themes TEXT NOT NULL,
        opening_tags TEXT,
        explanation TEXT,
        difficulty TEXT NOT NULL,
        source_game_id TEXT,
        source_ply INTEGER,
        is_daily INTEGER NOT NULL DEFAULT 0,
        daily_date TEXT,
        popularity INTEGER NOT NULL DEFAULT 90,
        plays INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        FOREIGN KEY (source_game_id) REFERENCES games(id) ON DELETE SET NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_puzzles_rating ON puzzles(rating)');
    await db.execute('CREATE INDEX idx_puzzles_source ON puzzles(source)');
    await db.execute('CREATE INDEX idx_puzzles_daily ON puzzles(daily_date)');

    await db.execute('''
      CREATE TABLE puzzle_progress (
        puzzle_id TEXT PRIMARY KEY,
        attempts INTEGER NOT NULL DEFAULT 0,
        solved_count INTEGER NOT NULL DEFAULT 0,
        failed_count INTEGER NOT NULL DEFAULT 0,
        last_result INTEGER,
        last_time_ms INTEGER,
        ease_factor REAL NOT NULL DEFAULT 2.5,
        interval_days INTEGER NOT NULL DEFAULT 0,
        next_review_at INTEGER,
        bookmarked INTEGER NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL,
        FOREIGN KEY (puzzle_id) REFERENCES puzzles(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_puzzle_progress_review ON puzzle_progress(next_review_at)',
    );

    await db.execute('''
      CREATE TABLE puzzle_attempts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        puzzle_id TEXT NOT NULL,
        solved INTEGER NOT NULL,
        used_hint INTEGER NOT NULL DEFAULT 0,
        time_ms INTEGER NOT NULL DEFAULT 0,
        rating_before INTEGER NOT NULL,
        rating_after INTEGER NOT NULL,
        attempted_at INTEGER NOT NULL,
        FOREIGN KEY (puzzle_id) REFERENCES puzzles(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_puzzle_attempts_time ON puzzle_attempts(attempted_at DESC)',
    );

    await db.execute('''
      CREATE TABLE lesson_progress (
        lesson_id TEXT PRIMARY KEY,
        status TEXT NOT NULL,
        completed_steps INTEGER NOT NULL DEFAULT 0,
        total_steps INTEGER NOT NULL DEFAULT 1,
        quiz_score INTEGER NOT NULL DEFAULT 0,
        quiz_total INTEGER NOT NULL DEFAULT 0,
        last_position_index INTEGER NOT NULL DEFAULT 0,
        completed_at INTEGER,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE training_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        activity_type TEXT NOT NULL,
        reference_id TEXT,
        duration_seconds INTEGER NOT NULL DEFAULT 0,
        metadata_json TEXT,
        completed_at INTEGER NOT NULL,
        day_key TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_training_logs_day ON training_logs(day_key)',
    );

    await db.execute('''
      CREATE TABLE coach_plans (
        id TEXT PRIMARY KEY,
        plan_date TEXT NOT NULL,
        duration_minutes INTEGER NOT NULL,
        goal TEXT NOT NULL,
        plan_json TEXT NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE rating_snapshots (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        profile_id TEXT,
        platform TEXT NOT NULL,
        speed TEXT NOT NULL,
        rating INTEGER NOT NULL,
        recorded_at INTEGER NOT NULL,
        game_id TEXT,
        UNIQUE(platform, speed, game_id)
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_rating_snapshots_speed ON rating_snapshots(speed, recorded_at)',
    );

    await db.execute('''
      CREATE TABLE sync_checkpoints (
        profile_id TEXT NOT NULL,
        archive_key TEXT NOT NULL,
        fetched_at INTEGER NOT NULL,
        game_count INTEGER NOT NULL DEFAULT 0,
        is_complete INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (profile_id, archive_key),
        FOREIGN KEY (profile_id) REFERENCES profiles(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE achievements (
        id TEXT PRIMARY KEY,
        unlocked_at INTEGER NOT NULL
      )
    ''');

    await _createV2Tables(db);
  }

  static Future<void> _createV2Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS analysis_queue (
        game_id TEXT PRIMARY KEY,
        mode TEXT NOT NULL,
        priority INTEGER NOT NULL DEFAULT 0,
        status TEXT NOT NULL DEFAULT 'pending',
        force_reanalyze INTEGER NOT NULL DEFAULT 0,
        completed_plies INTEGER NOT NULL DEFAULT 0,
        total_plies INTEGER NOT NULL DEFAULT 0,
        error_message TEXT,
        enqueued_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        FOREIGN KEY (game_id) REFERENCES games(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_analysis_queue_status ON analysis_queue(status, priority DESC, enqueued_at ASC)',
    );

    await db.execute('''
      CREATE TABLE IF NOT EXISTS coach_task_completions (
        day_key TEXT NOT NULL,
        task_id TEXT NOT NULL,
        completed_at INTEGER NOT NULL,
        PRIMARY KEY (day_key, task_id)
      )
    ''');
  }

  static Future<void> _onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await _createV2Tables(db);
    }
  }

  /// Removes all user data while preserving schema structure.
  Future<void> clearAllUserData({bool keepBundledPuzzles = true}) async {
    await _db.transaction((txn) async {
      await txn.delete('game_analyses');
      await txn.delete('rating_snapshots');
      await txn.delete('sync_checkpoints');
      await txn.delete('games');
      await txn.delete('profiles');
      await txn.delete('puzzle_attempts');
      await txn.delete('puzzle_progress');
      if (keepBundledPuzzles) {
        await txn.delete('puzzles', where: "source != 'lichess_starter'");
      } else {
        await txn.delete('puzzles');
      }
      await txn.delete('lesson_progress');
      await txn.delete('training_logs');
      await txn.delete('coach_plans');
      await txn.delete('achievements');
      await txn.delete('analysis_queue');
      await txn.delete('coach_task_completions');
    });
  }

  Future<void> close() => _db.close();
}
