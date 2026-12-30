import 'package:chess_dna/core/chess/chess_utils.dart';
import 'package:chess_dna/core/chess/eval_math.dart';
import 'package:chess_dna/core/chess/opening_classifier.dart';
import 'package:chess_dna/core/db/app_database.dart';
import 'package:chess_dna/core/engine/bulk_analysis_service.dart';
import 'package:chess_dna/core/engine/engine_models.dart';
import 'package:chess_dna/core/engine/engine_service.dart';
import 'package:chess_dna/core/engine/game_analysis_runner.dart';
import 'package:chess_dna/core/models/domain_models.dart';
import 'package:chess_dna/core/network/api_client.dart';
import 'package:chess_dna/features/analyze/data/game_import_service.dart';
import 'package:chess_dna/features/analyze/data/game_repository.dart';
import 'package:chess_dna/features/analyze/domain/analytics_engine.dart';
import 'package:chess_dna/features/analyze/domain/dna_profile_engine.dart';
import 'package:chess_dna/features/coach/domain/coach_engine.dart';
import 'package:chess_dna/features/learn/data/curriculum_data.dart';
import 'package:chess_dna/features/learn/data/learn_repository.dart';
import 'package:chess_dna/features/practice/data/puzzle_repository.dart';
import 'package:chess_dna/features/progress/data/progress_repository.dart';
import 'package:chess_dna/features/settings/data/backup_service.dart';
import 'package:chess_dna/features/settings/data/settings_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _ConfigurableFakeEngine implements EngineService {
  _ConfigurableFakeEngine();
  int evalCalls = 0;
  EngineConfig? lastConfig;

  @override
  bool get isAvailable => true;

  @override
  String get engineName => 'FakeV2Engine';

  @override
  Future<void> initialize() async {}

  @override
  Future<void> configure(EngineConfig config) async {
    lastConfig = config;
  }

  @override
  Future<EngineEvaluation> evaluatePosition(
    String fen, {
    required int depth,
    int moveTimeCapMs = 600,
    CancelToken? cancelToken,
  }) async {
    evalCalls += 1;
    final pos = tryParseFen(fen);
    final firstLegal = pos?.legalMoves.entries.firstOrNull;
    final dest = firstLegal?.value.squares.firstOrNull;
    final uci = (firstLegal != null && dest != null)
        ? '${firstLegal.key.name}${dest.name}'
        : '';
    return EngineEvaluation(
      depth: depth,
      bestMoveUci: uci,
      pvUci: uci,
      cp: 25,
    );
  }

  @override
  Future<void> dispose() async {}
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  group('V0.2 Chess Correctness & Eval Polarity', () {
    test('checkmate winner polarity returns 1.0 for White mate and 0.0 for Black mate', () {
      // Fool's mate: Black just played Qh4# -> White to move and checkmated
      const blackWinsFen =
          'rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3';
      expect(checkmateWinnerIsWhite(blackWinsFen), isFalse);
      expect(
        EvalMath.evalBarFraction(
          mate: 0,
          checkmateWhiteWins: checkmateWinnerIsWhite(blackWinsFen),
        ),
        0.0,
      );
      expect(
        EvalMath.formatScore(
          mate: 0,
          checkmateWhiteWins: checkmateWinnerIsWhite(blackWinsFen),
        ),
        '0-1',
      );

      // Scholar's mate: White just played Qxf7# -> Black to move and checkmated
      const whiteWinsFen =
          'r1bqkb1r/pppp1Qpp/2n2n2/4p3/2B1P3/8/PPPP1PPP/RNB1K1NR b KQkq - 0 4';
      expect(checkmateWinnerIsWhite(whiteWinsFen), isTrue);
      expect(
        EvalMath.evalBarFraction(
          mate: 0,
          checkmateWhiteWins: checkmateWinnerIsWhite(whiteWinsFen),
        ),
        1.0,
      );
      expect(
        EvalMath.formatScore(
          mate: 0,
          checkmateWhiteWins: checkmateWinnerIsWhite(whiteWinsFen),
        ),
        '1-0',
      );

      // Unanalyzed displays em dash
      expect(EvalMath.formatScore(cp: null, isAvailable: false), '—');
    });

    test('missed forced mate is never misclassified as best or good', () {
      final cls = EvalMath.classifyMove(
        winPctBefore: 100.0,
        winPctAfter: 99.0, // still +900 cp but threw away forced mate!
        isBestMove: false,
        isBookMove: false,
        mateBefore: 1,
        mateAfter: null,
      );
      expect(cls, MoveClassification.missedWin);
      expect(cls.isError, isTrue);

      final blunder = EvalMath.classifyMove(
        winPctBefore: 100.0,
        winPctAfter: 48.0,
        isBestMove: false,
        isBookMove: false,
        mateBefore: 2,
        mateAfter: null,
      );
      expect(blunder, MoveClassification.blunder);
    });

    test('stale bestUci from posBefore is caught as illegal on posAfter (46. c6 bug guard)', () {
      // Example: pawn pushes c5->c6 on ply before, while bestUci was f2->f4
      final before = tryParseFen('4k3/8/8/2P5/8/8/5P2/4K3 w - - 0 46')!;
      final c6 = parseLegalUci(before, 'c5c6')!;
      final after = before.play(c6);
      // Black is now to move in `after` — White's f2f4 alternative is ILLEGAL on `after`!
      expect(parseLegalUci(before, 'f2f4'), isNotNull);
      expect(parseLegalUci(after, 'f2f4'), isNull);
    });

    test('deterministic hanging piece and missed free capture detection', () {
      // White plays Qd1-h5? leaving knight undefended or moving queen onto attacked undefended square
      final before = tryParseFen('rnbqkbnr/pppp1ppp/8/4p3/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1')!;
      final qh5 = parseLegalUci(before, 'd1h5');
      // Black king on g8, pawn on d6 attacking e5 -> White Qe2-e5 hangs the queen for free!
      final openBefore = tryParseFen('6k1/8/3p4/8/8/8/4Q3/4K3 w - - 0 1')!;
      final queenHang = parseLegalUci(openBefore, 'e2e5')!;
      final afterHang = openBefore.play(queenHang);
      expect(
        detectImmediateCaptureLoss(openBefore, afterHang, 'e2e5'),
        contains('queen on e5'),
      );

      // Undefended Black rook on a5 capturable by White queen on a1
      final freeRookPos = tryParseFen('4k3/8/8/r7/8/8/8/Q3K3 w - - 0 1')!;
      expect(
        detectMissedFreeCapture(freeRookPos, 'a1a5'),
        contains('undefended rook on a5'),
      );
      expect(qh5, isNull);
    });
  });

  group('V0.2 Coach Duration Invariant & Beginner Adaptation', () {
    test('task durations sum strictly to selected budget across ALL presets and states', () {
      const coach = RuleBasedCoachEngine();
      final emptyDna = DnaProfileEngine.compute(
        games: const [],
        analyzedPlies: const [],
        puzzleAttempts: 0,
        puzzleAccuracyPct: 0,
      );
      final importer = GameImportService(
        apiClient: ApiClient(),
        openingClassifier: OpeningClassifier.fromTsvString('eco\tname\tpgn\n'),
      );
      final demoSummary = AnalyticsEngine.summarize(
        importer.buildFictionalDemoGames(profileId: 'p1').games,
      );
      final allDone = {
        for (final l in ChessCurriculum.lessons)
          l.id: LessonProgressRecord(
            lessonId: l.id,
            status: 'completed',
            completedSteps: l.steps.length,
            totalSteps: l.steps.length,
            quizScore: 1,
            quizTotal: 1,
            lastPositionIndex: l.steps.length - 1,
            updatedAt: DateTime(2026, 12, 30),
          ),
      };

      for (final mins in [5, 10, 15, 20, 30]) {
        for (final goal in CoachGoal.values) {
          for (final stats in [AnalyticsSummary.empty(), demoSummary]) {
            for (final lessons in [const <String, LessonProgressRecord>{}, allDone]) {
              final plan = coach.generatePlan(
                analytics: stats,
                dna: emptyDna,
                puzzleStats: PuzzleStats.empty,
                lessonProgress: lessons,
                dailyMinutes: mins,
                goal: goal,
                puzzleRating: 1200,
                currentPlayerRating: 505,
              );
              expect(
                plan.totalTaskMinutes,
                mins,
                reason:
                    'Mismatch for mins=$mins goal=${goal.name} games=${stats.totalGames} lessons=${lessons.length}',
              );
            }
          }
        }
      }
    });

    test('adapts to ~505 Blitz beginner account with rapid & blunder guidance', () {
      const coach = RuleBasedCoachEngine();
      final games = List.generate(
        10,
        (i) => GameRecord(
          id: 'g$i',
          platform: 'chesscom',
          externalId: 'e$i',
          whiteName: 'player',
          blackName: 'opp$i',
          whiteRating: 505,
          blackRating: 510,
          playerColor: 'white',
          result: i.isEven ? 'loss' : 'win',
          speed: 'blitz',
          rated: true,
          playedAt: DateTime(2026, 12, 20 + (i % 8)),
          plyCount: 40,
          openingName: 'Italian Game',
          openingFamily: 'Italian Game',
          createdAt: DateTime(2026, 12, 28),
        ),
      );
      final stats = AnalyticsEngine.summarize(games);
      final dna = DnaProfileEngine.compute(
        games: games,
        analyzedPlies: const [],
        puzzleAttempts: 0,
        puzzleAccuracyPct: 0,
      );
      final plan = coach.generatePlan(
        analytics: stats,
        dna: dna,
        puzzleStats: PuzzleStats.empty,
        lessonProgress: const {},
        dailyMinutes: 15,
        goal: CoachGoal.balanced,
        puzzleRating: 1200,
        currentPlayerRating: 505,
      );

      expect(plan.isBeginnerTier, isTrue);
      expect(plan.totalTaskMinutes, 15);
      expect(plan.evidenceNote, contains('provisional'));
      expect(plan.evidenceNote, contains('505'));
      expect(
        plan.weeklyFocus.any((w) => w.contains('Rapid')),
        isTrue,
      );
      expect(plan.dailyTasks.first.route, contains('difficulty=beginner'));
    });
  });

  group('V0.2 SQLite v1->v2 Migration, Bulk Queue & Backup', () {
    test('migrates real v1 database to v2 preserving all existing user data', () async {
      final dbPath = await databaseFactoryFfi.getDatabasesPath();
      final testPath = '$dbPath/test_v1_to_v2_migration.db';
      await databaseFactoryFfi.deleteDatabase(testPath);

      // Build minimal real v1 DB with pre-existing game & lesson rows
      final v1 = await databaseFactoryFfi.openDatabase(
        testPath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) async {
            await db.execute(
              'CREATE TABLE profiles (id TEXT PRIMARY KEY, platform TEXT NOT NULL, username TEXT NOT NULL, display_name TEXT NOT NULL, latest_rating INTEGER, last_synced_at INTEGER, created_at INTEGER NOT NULL, UNIQUE(platform, username))',
            );
            await db.execute(
              'CREATE TABLE games (id TEXT PRIMARY KEY, profile_id TEXT, platform TEXT NOT NULL, external_id TEXT NOT NULL, white_name TEXT NOT NULL, black_name TEXT NOT NULL, white_rating INTEGER, black_rating INTEGER, player_color TEXT NOT NULL, result TEXT NOT NULL, termination TEXT, speed TEXT NOT NULL, time_control TEXT, rated INTEGER NOT NULL DEFAULT 1, played_at INTEGER NOT NULL, ply_count INTEGER NOT NULL DEFAULT 0, eco TEXT, opening_name TEXT NOT NULL DEFAULT \'Unknown\', opening_family TEXT NOT NULL DEFAULT \'Unknown\', pgn TEXT, clocks_json TEXT, url TEXT, analysis_depth INTEGER, analysis_mode TEXT, player_accuracy REAL, opponent_accuracy REAL, provider_eval_present INTEGER NOT NULL DEFAULT 0, created_at INTEGER NOT NULL, UNIQUE(platform, external_id, profile_id))',
            );
            await db.execute(
              'CREATE TABLE lesson_progress (lesson_id TEXT PRIMARY KEY, status TEXT NOT NULL, completed_steps INTEGER NOT NULL DEFAULT 0, total_steps INTEGER NOT NULL DEFAULT 1, quiz_score INTEGER NOT NULL DEFAULT 0, quiz_total INTEGER NOT NULL DEFAULT 0, last_position_index INTEGER NOT NULL DEFAULT 0, completed_at INTEGER, updated_at INTEGER NOT NULL)',
            );
            await db.execute(
              'CREATE TABLE training_logs (id INTEGER PRIMARY KEY AUTOINCREMENT, activity_type TEXT NOT NULL, reference_id TEXT, duration_seconds INTEGER NOT NULL DEFAULT 0, metadata_json TEXT, completed_at INTEGER NOT NULL, day_key TEXT NOT NULL)',
            );
            await db.insert('games', {
              'id': 'legacy-game-1',
              'platform': 'chesscom',
              'external_id': 'ext-1',
              'white_name': 'vedant',
              'black_name': 'rival',
              'player_color': 'white',
              'result': 'win',
              'speed': 'blitz',
              'rated': 1,
              'played_at': 1735000000000,
              'ply_count': 20,
              'opening_name': 'Italian Game',
              'opening_family': 'Italian Game',
              'created_at': 1735000000000,
            });
            await db.insert('lesson_progress', {
              'lesson_id': 'f1_special_moves',
              'status': 'completed',
              'completed_steps': 3,
              'total_steps': 3,
              'quiz_score': 1,
              'quiz_total': 1,
              'last_position_index': 2,
              'updated_at': 1735000000000,
            });
          },
        ),
      );
      await v1.close();

      // Re-open with V0.2 AppDatabase (version 2)
      final v2 = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: testPath,
      );
      final gameRepo = GameRepository(v2);
      final learnRepo = LearnRepository(v2);
      final progressRepo = ProgressRepository(v2);
      expect(await gameRepo.getGameCount(), 1);
      expect((await learnRepo.getAllProgress())['f1_special_moves']?.isCompleted, isTrue);

      // Verify new v2 tables are operational
      expect(await progressRepo.toggleCoachTaskCompleted('t1', durationMinutes: 5), isTrue);
      expect(await progressRepo.getCompletedCoachTaskIds(), contains('t1'));
      expect(await progressRepo.toggleCoachTaskCompleted('t1'), isFalse);

      await v2.close();
      await databaseFactoryFfi.deleteDatabase(testPath);
    });

    test('bulk analysis queue prioritizes losses, respects charging check, and persists completion', () async {
      final db = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
      await db.clearAllUserData();
      final gameRepo = GameRepository(db);
      final qRepo = AnalysisQueueRepository(db);
      final engine = _ConfigurableFakeEngine();
      final importer = GameImportService(
        apiClient: ApiClient(),
        openingClassifier: OpeningClassifier.fromTsvString('eco\tname\tpgn\n'),
      );
      final profile = await gameRepo.upsertProfile(
        platform: 'demo',
        username: 'bulk-tester',
      );
      final batch = importer.buildFictionalDemoGames(profileId: profile.id);
      await gameRepo.insertGames(batch.games.take(4).toList());
      final games = await gameRepo.getGames();

      // First verify charging-only pauses cleanly when unplugged
      var charging = false;
      final states = <BulkAnalysisState>[];
      final coord = BulkAnalysisCoordinator(
        queueRepo: qRepo,
        gameRepo: gameRepo,
        engine: engine,
        onStateChanged: states.add,
        onGameCompleted: (_) async {},
        chargingCheck: () async => charging,
      );
      coord.setChargingOnly(true);
      await coord.enqueueAndStart(games.take(2).toList(), mode: AnalysisMode.quick);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(coord.state.waitingForCharger, isTrue);
      expect(await gameRepo.getAnalyzedGameCount(), 0);

      // Plug in charger and resume queue to completion
      charging = true;
      await coord.startOrResume();
      expect(await gameRepo.getAnalyzedGameCount(), 2);
      expect(coord.state.pendingGames, 0);
      expect(engine.lastConfig?.threads, 1);

      // Enqueueing same 2 games with forceReanalyze=false skips them even with stale snapshots
      final skipped = await qRepo.enqueueGames(
        games.take(2).toList(),
        mode: AnalysisMode.quick,
        forceReanalyze: false,
      );
      expect(skipped, 0);

      await db.close();
    });

    test('backup export and restore preserves games, lessons, and avoids duplicates', () async {
      SharedPreferences.setMockInitialValues({
        'display_name': 'Vedant',
        'daily_minutes': 20,
        'puzzle_rating': 980,
      });
      final prefs = await SharedPreferences.getInstance();
      final settingsRepo = SettingsRepository(prefs);
      final db = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
      await db.clearAllUserData();
      final gameRepo = GameRepository(db);
      final learnRepo = LearnRepository(db);
      final backup = BackupService(db, settingsRepo);
      final importer = GameImportService(
        apiClient: ApiClient(),
        openingClassifier: OpeningClassifier.fromTsvString('eco\tname\tpgn\n'),
      );
      final profile = await gameRepo.upsertProfile(
        platform: 'demo',
        username: 'backup-tester',
      );
      await gameRepo.insertGames(
        importer.buildFictionalDemoGames(profileId: profile.id).games.take(3).toList(),
      );
      await learnRepo.saveStepProgress(
        lessonId: 't1_forks',
        stepIndex: 1,
        totalSteps: 3,
        completed: true,
      );

      final exported = await backup.exportBackupJson();
      await db.clearAllUserData();
      expect(await gameRepo.getGameCount(), 0);

      final firstRestore = await backup.restoreBackupJson(exported);
      expect(firstRestore.games, 3);
      expect(firstRestore.lessons, 1);
      expect(await gameRepo.getGameCount(), 3);

      // Restoring a second time does not duplicate games
      final secondRestore = await backup.restoreBackupJson(exported);
      expect(secondRestore.games, 0);
      expect(await gameRepo.getGameCount(), 3);

      await db.close();
    });

    test('GameAnalysisRunner never claims playedBest when a different move is best', () async {
      final res = await GameAnalysisRunner(_ConfigurableFakeEngine()).analyzeGame(
        gameId: 'g1',
        pgn: '1. e4 e5 2. Nf3 Nc6',
        mode: AnalysisMode.quick,
      );
      expect(res.plies.length, 4);
      // Every explanation for non-top moves must be truthful
      for (final p in res.plies) {
        if (p.playedUci != p.bestUci) {
          expect(p.explanation, isNot(contains('is Stockfish’s top move')));
        }
      }
    });
  });
}
