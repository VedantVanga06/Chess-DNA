import 'dart:io';

import 'package:chess_dna/core/db/app_database.dart';
import 'package:chess_dna/core/engine/engine_asset_manager.dart';
import 'package:chess_dna/core/network/api_client.dart';
import 'package:chess_dna/core/theme/board_themes.dart';
import 'package:chess_dna/features/analyze/data/game_import_service.dart';
import 'package:chess_dna/features/analyze/data/game_repository.dart';
import 'package:chess_dna/features/analyze/domain/analytics_engine.dart';
import 'package:chess_dna/features/analyze/domain/dna_profile_engine.dart';
import 'package:chess_dna/features/coach/domain/coach_engine.dart';
import 'package:chess_dna/features/learn/data/learn_repository.dart';
import 'package:chess_dna/features/practice/data/puzzle_repository.dart';
import 'package:chess_dna/features/progress/data/progress_repository.dart';
import 'package:chess_dna/features/settings/data/backup_service.dart';
import 'package:chess_dna/features/settings/data/settings_repository.dart';
import 'package:chess_dna/core/chess/opening_classifier.dart';
import 'package:chess_dna/core/models/domain_models.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _OfflineApi extends ApiClient {
  @override
  Future<http.Response> get(
    Uri uri, {
    String accept = 'application/json',
    CancelToken? cancelToken,
    Duration? timeout,
  }) async => throw const AppException('Offline test', code: 'offline');
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  group('V0.2.1 Board Coordinates & Coach Fixes', () {
    test('Forest theme disables coordinates on base background and flips blackCoordBackground', () {
      final scheme = AppBoardTheme.forest.colorScheme;
      expect(scheme.background.coordinates, isFalse);
      expect(scheme.whiteCoordBackground.coordinates, isTrue);
      expect(scheme.whiteCoordBackground.orientation, Side.white);
      expect(scheme.blackCoordBackground.coordinates, isTrue);
      expect(scheme.blackCoordBackground.orientation, Side.black);
    });

    test('Coach never outputs ~null across zero-game and unrated states', () {
      const coach = RuleBasedCoachEngine();
      final emptyDna = DnaProfileEngine.compute(
        games: const [],
        analyzedPlies: const [],
        puzzleAttempts: 0,
        puzzleAccuracyPct: 0,
      );

      // Zero games, null rating
      final zeroPlan = coach.generatePlan(
        analytics: AnalyticsSummary.empty(),
        dna: emptyDna,
        puzzleStats: PuzzleStats.empty,
        lessonProgress: const {},
        dailyMinutes: 15,
        goal: CoachGoal.balanced,
        puzzleRating: 1200,
        currentPlayerRating: null,
      );
      expect(zeroPlan.prioritySummary, isNot(contains('null')));
      expect(zeroPlan.evidenceNote, isNot(contains('null')));
      expect(zeroPlan.prioritySummary, isNot(contains('5 recent losses')));
      expect(zeroPlan.prioritySummary, isNot(contains('0 game(s)')));

      // Games present, but null rating (e.g. unrated local PGN)
      final unratedGames = [
        GameRecord(
          id: 'u1',
          platform: 'pgn',
          externalId: 'u1',
          whiteName: 'me',
          blackName: 'opp',
          playerColor: 'white',
          result: 'loss',
          speed: 'rapid',
          rated: false,
          playedAt: DateTime(2026, 12, 30),
          plyCount: 30,
          openingName: 'Italian Game',
          openingFamily: 'Italian Game',
          createdAt: DateTime(2026, 12, 30),
        ),
      ];
      final unratedPlan = coach.generatePlan(
        analytics: AnalyticsEngine.summarize(unratedGames),
        dna: emptyDna,
        puzzleStats: PuzzleStats.empty,
        lessonProgress: const {},
        dailyMinutes: 15,
        goal: CoachGoal.balanced,
        puzzleRating: 1200,
        currentPlayerRating: null,
      );
      expect(unratedPlan.prioritySummary, isNot(contains('null')));
      expect(unratedPlan.prioritySummary, isNot(contains('At ~')));
      expect(unratedPlan.evidenceNote, isNot(contains('null')));
      expect(unratedPlan.totalTaskMinutes, 15);
    });
  });

  group('V0.2.1 Personalized Daily Puzzle & Progress Calendar', () {
    test('personalized daily puzzle matches rating band, is deterministic per day, and prefers weak motifs', () async {
      final db = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
      final repo = PuzzleRepository(db, _OfflineApi());
      final json = File('assets/puzzles/starter_puzzles.json').readAsStringSync();
      await repo.seedFromJsonString(json);

      final day = DateTime(2027, 1, 1);
      final pickA = await repo.getPersonalizedDailyPuzzle(
        targetRating: 1300,
        weakThemes: const ['fork'],
        date: day,
      );
      final pickB = await repo.getPersonalizedDailyPuzzle(
        targetRating: 1300,
        weakThemes: const ['fork'],
        date: day,
      );
      expect(pickA, isNotNull);
      expect(pickA!.id, pickB!.id);
      expect((pickA.rating - 1300).abs(), lessThanOrEqualTo(260));
      expect(pickA.themes, contains('fork'));

      final nextDayPick = await repo.getPersonalizedDailyPuzzle(
        targetRating: 1300,
        weakThemes: const ['fork'],
        date: DateTime(2027, 1, 2),
      );
      expect(nextDayPick, isNotNull);
      expect(nextDayPick!.id, isNot(pickA.id));

      await db.close();
    });

    test('ProgressSnapshot aggregates daily summaries and streaks accurately', () async {
      final db = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
      final repo = ProgressRepository(db);
      await repo.logActivity(
        activityType: 'puzzle',
        referenceId: 'p1',
        durationSeconds: 120,
      );
      await repo.logActivity(
        activityType: 'lesson',
        referenceId: 'l1',
        durationSeconds: 180,
      );
      final snap = await repo.getSnapshot();
      expect(snap.currentStreakDays, 1);
      expect(snap.longestStreakDays, 1);
      expect(snap.todayMinutes, 5);
      expect(snap.daySummaries.length, 1);
      final todaySummary = snap.daySummaries.values.first;
      expect(todaySummary.totalCount, 2);
      expect(todaySummary.byType['puzzle'], 1);
      expect(todaySummary.byType['lesson'], 1);

      await db.close();
    });
  });

  group('V0.2.1 Backup Idempotency & Engine Assets', () {
    test('repeated restore does not duplicate puzzle attempts, training logs, or coach completions', () async {
      SharedPreferences.setMockInitialValues({
        'display_name': 'Vedant',
        'daily_minutes': 20,
        'puzzle_rating': 1150,
      });
      final prefs = await SharedPreferences.getInstance();
      final settingsRepo = SettingsRepository(prefs);
      final db = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
      final gameRepo = GameRepository(db);
      final learnRepo = LearnRepository(db);
      final puzzleRepo = PuzzleRepository(db, _OfflineApi());
      final progressRepo = ProgressRepository(db);
      final backup = BackupService(db, settingsRepo);

      final json = File('assets/puzzles/starter_puzzles.json').readAsStringSync();
      await puzzleRepo.seedFromJsonString(json);
      final pz = (await puzzleRepo.getPuzzles(limit: 1)).first;
      await puzzleRepo.recordAttempt(
        puzzle: pz,
        solved: true,
        usedHint: false,
        timeMs: 5000,
        currentRating: 1150,
      );

      final importer = GameImportService(
        apiClient: _OfflineApi(),
        openingClassifier: OpeningClassifier.fromTsvString('eco\tname\tpgn\n'),
      );
      final profile = await gameRepo.upsertProfile(
        platform: 'demo',
        username: 'idempotent-tester',
      );
      await gameRepo.insertGames(
        importer.buildFictionalDemoGames(profileId: profile.id).games.take(2).toList(),
      );
      await learnRepo.saveStepProgress(
        lessonId: 't1_forks',
        stepIndex: 1,
        totalSteps: 3,
        completed: true,
      );
      await progressRepo.toggleCoachTaskCompleted('task_1', durationMinutes: 6);

      final exported = await backup.exportBackupJson();
      await db.clearAllUserData();

      await backup.restoreBackupJson(exported);
      await backup.restoreBackupJson(exported); // restore a second time!

      final attemptsCount = Sqflite.firstIntValue(
        await db.raw.rawQuery('SELECT COUNT(*) FROM puzzle_attempts'),
      );
      final logsCount = Sqflite.firstIntValue(
        await db.raw.rawQuery('SELECT COUNT(*) FROM training_logs'),
      );
      final coachCount = Sqflite.firstIntValue(
        await db.raw.rawQuery('SELECT COUNT(*) FROM coach_task_completions'),
      );
      expect(attemptsCount, 1);
      expect(logsCount, 1);
      expect(coachCount, 1);
      expect(await gameRepo.getGameCount(), 2);

      await db.close();
    });

    test('EngineAssetManager exposes official verified Stockfish 18 NNUE specs', () {
      expect(EngineAssetManager.smallNet.expectedBytes, 3519630);
      expect(
        EngineAssetManager.smallNet.sha256Hex,
        '37f18f62d772f3107e1d6aaca3898c130c3c86f2ab63e6555fbbca20635a899d',
      );
      expect(EngineAssetManager.bigNet.expectedBytes, 108919594);
      expect(
        EngineAssetManager.bigNet.sha256Hex,
        'c288c895ea924429ea9092e3f36b2b3c1f00f2a3a4c759ff7e57e79e3b43e4a7',
      );
    });
  });
}
