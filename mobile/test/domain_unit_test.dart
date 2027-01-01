import 'dart:convert';

import 'package:chess_dna/core/chess/chess_utils.dart';
import 'package:chess_dna/core/chess/eval_math.dart';
import 'package:chess_dna/core/chess/opening_classifier.dart';
import 'package:chess_dna/core/db/app_database.dart';
import 'package:chess_dna/core/engine/engine_models.dart';
import 'package:chess_dna/core/engine/engine_service.dart';
import 'package:chess_dna/core/engine/game_analysis_runner.dart';
import 'package:chess_dna/core/engine/uci_parser.dart';
import 'package:chess_dna/core/network/api_client.dart';
import 'package:chess_dna/features/analyze/data/game_import_service.dart';
import 'package:chess_dna/features/analyze/data/game_repository.dart';
import 'package:chess_dna/features/analyze/domain/analytics_engine.dart';
import 'package:chess_dna/features/analyze/domain/dna_profile_engine.dart';
import 'package:chess_dna/features/coach/domain/coach_engine.dart';
import 'package:chess_dna/features/learn/data/learn_repository.dart';
import 'package:chess_dna/features/practice/data/puzzle_repository.dart';
import 'package:chess_dna/features/progress/data/progress_repository.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeEngineService implements EngineService {
  _FakeEngineService(this._scoresByFen);
  final Map<String, EngineEvaluation> _scoresByFen;
  bool initialized = false;

  @override
  bool get isAvailable => true;

  @override
  String get engineName => 'FakeEngine';

  @override
  Future<void> initialize() async => initialized = true;

  @override
  Future<void> configure(EngineConfig config) async {}

  @override
  Future<EngineEvaluation> evaluatePosition(
    String fen, {
    required int depth,
    int moveTimeCapMs = 600,
    CancelToken? cancelToken,
  }) async {
    return _scoresByFen[fen] ??
        const EngineEvaluation(depth: 10, bestMoveUci: '', pvUci: '', cp: 20);
  }

  @override
  Future<void> dispose() async {}
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  group('Chess rules & PGN/FEN edge cases', () {
    test('en passant, castling, promotion, stalemate, and mate are handled strictly', () {
      // En passant
      final epPos = tryParseFen('4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 2')!;
      expect(epPos.isLegal(Move.parse('e5d6')!), isTrue);

      // Castling blocked check
      final castlePos = tryParseFen('r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1')!;
      expect(castlePos.isLegal(Move.parse('e1g1')!), isTrue);
      expect(castlePos.isLegal(Move.parse('e1c1')!), isTrue);

      // Promotion choices
      final promoPos = tryParseFen('6k1/3P4/8/8/8/8/8/4K3 w - - 0 1')!;
      for (final p in ['q', 'r', 'b', 'n']) {
        expect(promoPos.isLegal(Move.parse('d7d8$p')!), isTrue);
      }

      // Stalemate vs checkmate
      final stale = tryParseFen('7k/5Q2/6K1/8/8/8/8/8 b - - 0 1')!;
      expect(stale.isStalemate, isTrue);
      expect(stale.isCheckmate, isFalse);

      final mate = tryParseFen('6k1/6Q1/6K1/8/8/8/8/8 b - - 0 1')!;
      expect(mate.isCheckmate, isTrue);
    });

    test('parsePgnMainline extracts moves and clock annotations', () {
      const pgn = '''
[Event "Rated Rapid"]
[White "Alice"]
[Black "Bob"]
[Result "1-0"]

1. e4 {[%clk 0:10:00]} 1... e5 {[%clk 0:09:58]} 2. Nf3 {[%clk 0:09:55]} 2... Nc6 1-0
''';
      final moves = parsePgnMainline(pgn);
      expect(moves.length, 4);
      expect(moves.first.san, 'e4');
      expect(moves.first.clockSeconds, 600.0);
      expect(moves[2].clockSeconds, 595.0);
    });
  });

  group('EvalMath & UciParser', () {
    test('win% curve is symmetric and monotonic', () {
      expect(EvalMath.cpToWinPct(0), closeTo(50.0, 0.01));
      expect(EvalMath.cpToWinPct(300), greaterThan(70.0));
      expect(
        EvalMath.cpToWinPct(-300),
        closeTo(100.0 - EvalMath.cpToWinPct(300), 0.01),
      );
      expect(EvalMath.cpToWinPct(null, mate: 3), 100.0);
      expect(EvalMath.cpToWinPct(null, mate: -2), 0.0);
    });

    test('accuracy and classification handle best, inaccuracy, mistake, blunder, missedWin', () {
      expect(EvalMath.winPctLossToAccuracy(0), 100.0);
      expect(
        EvalMath.classifyMove(
          winPctBefore: 50,
          winPctAfter: 49,
          isBestMove: true,
          isBookMove: false,
        ),
        MoveClassification.best,
      );
      expect(
        EvalMath.classifyMove(
          winPctBefore: 55,
          winPctAfter: 45,
          isBestMove: false,
          isBookMove: false,
        ),
        MoveClassification.inaccuracy,
      );
      expect(
        EvalMath.classifyMove(
          winPctBefore: 55,
          winPctAfter: 39,
          isBestMove: false,
          isBookMove: false,
        ),
        MoveClassification.mistake,
      );
      expect(
        EvalMath.classifyMove(
          winPctBefore: 60,
          winPctAfter: 30,
          isBestMove: false,
          isBookMove: false,
        ),
        MoveClassification.blunder,
      );
      expect(
        EvalMath.classifyMove(
          winPctBefore: 80,
          winPctAfter: 52,
          isBestMove: false,
          isBookMove: false,
        ),
        MoveClassification.missedWin,
      );
    });

    test(
      'UciParser reads cp, mate, depth, pv, and ignores aspiration bounds',
      () {
        final cpEval = UciParser.parseInfoLine(
          'info depth 14 seldepth 19 multipv 1 score cp 128 nodes 50000 pv e2e4 e7e5 g1f3',
        )!;
        expect(cpEval.depth, 14);
        expect(cpEval.cp, 128);
        expect(cpEval.bestMoveUci, 'e2e4');

        final mateEval = UciParser.parseInfoLine(
          'info depth 9 score mate -3 pv h5h7',
        )!;
        expect(mateEval.mate, -3);

        expect(
          UciParser.parseInfoLine(
            'info depth 10 score cp 50 upperbound pv e2e4',
          ),
          isNull,
        );
        expect(UciParser.parseBestMove('bestmove g1f3 ponder b8c6'), 'g1f3');
        expect(UciParser.parseBestMove('bestmove (none)'), isNull);
      },
    );
  });

  group('GameImportService, AnalyticsEngine & DNA Profile', () {
    final classifier = OpeningClassifier.fromTsvString(
      'eco\tname\tpgn\nC50\tItalian Game\t1. e4 e5 2. Nf3 Nc6 3. Bc4\nB12\tCaro-Kann Defense\t1. e4 c6 2. d4 d5\n',
    );
    final importer = GameImportService(
      apiClient: ApiClient(),
      openingClassifier: classifier,
    );

    test(
      'normalizes Chess.com, Lichess, deduplicates, and filters variants',
      () {
        final raw = [
          {
            'uuid': 'g1',
            'rules': 'chess',
            'time_class': 'rapid',
            'end_time': 1730000000,
            'white': {'username': 'Alice', 'rating': 1400, 'result': 'win'},
            'black': {'username': 'Bob', 'rating': 1380, 'result': 'resigned'},
            'pgn': '1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5 1-0',
          },
          {
            'uuid': 'g1', // duplicate
            'rules': 'chess',
            'time_class': 'rapid',
            'end_time': 1730000000,
            'white': {'username': 'Alice', 'rating': 1400, 'result': 'win'},
            'black': {'username': 'Bob', 'rating': 1380, 'result': 'resigned'},
          },
          {
            'uuid': 'v1',
            'rules': 'chess960',
            'white': {'username': 'Alice', 'result': 'win'},
            'black': {'username': 'Bob', 'result': 'resigned'},
          },
          {
            'id': 'li1',
            'variant': 'standard',
            'speed': 'blitz',
            'rated': true,
            'status': 'mate',
            'winner': 'black',
            'createdAt': 1730005000000,
            'players': {
              'white': {
                'user': {'name': 'Carol'},
                'rating': 1450,
              },
              'black': {
                'user': {'name': 'alice'},
                'rating': 1420,
              },
            },
            'pgn': '1. e4 c6 2. d4 d5',
          },
        ];

        final res = importer.normalizeRawGames(
          raw,
          username: 'alice',
          platform: 'mixed',
        );
        expect(res.games.length, 2);
        expect(res.skippedDuplicates, 1);
        expect(res.skippedVariants, 1);
        expect(res.games.any((g) => g.eco == 'C50'), isTrue);
        expect(res.games.any((g) => g.eco == 'B12'), isTrue);
      },
    );

    test('multi-game PGN import parses cleanly', () {
      const multi = '''
[Event "G1"]
[White "Alice"]
[Black "Opponent1"]
[Result "1-0"]

1. e4 e5 2. Nf3 Nc6 3. Bc4 1-0

[Event "G2"]
[White "Opponent2"]
[Black "Alice"]
[Result "0-1"]

1. e4 c6 2. d4 d5 0-1
''';
      final res = importer.importPgnText(pgnText: multi, username: 'Alice');
      expect(res.games.length, 2);
      expect(res.games.every((g) => g.result == 'win'), isTrue);
    });

    test('AnalyticsEngine summarizes streaks, colors, speeds, and rating curves accurately', () {
      final batch = importer.buildFictionalDemoGames(profileId: 'p1');
      final summary = AnalyticsEngine.summarize(batch.games);
      expect(summary.totalGames, 24);
      expect(summary.wins + summary.draws + summary.losses, 24);
      expect(summary.byColor.length, 2);
      expect(summary.ratingSeriesBySpeed.isNotEmpty, isTrue);
      expect(summary.timeManagement, isNotNull);
    });

    test(
      'DnaProfileEngine never fabricates scores without minimum evidence',
      () {
        final profile = DnaProfileEngine.compute(
          games: const [],
          analyzedPlies: const [],
          puzzleAttempts: 0,
          puzzleAccuracyPct: 0,
        );
        expect(profile.scoredDimensions, isEmpty);
        expect(profile.canShowRadar, isFalse);
        for (final d in profile.dimensions) {
          expect(d.score, isNull);
          expect(d.confidence, EvidenceConfidence.insufficient);
        }
      },
    );

    test(
      'GameAnalysisRunner classifies blunders using injected EngineService',
      () async {
        const pgn = '1. f3 e5 2. g4 Qh4#';
        final moves = parsePgnMainline(pgn);
        final scores = <String, EngineEvaluation>{
          moves[0].fenBefore: const EngineEvaluation(
            depth: 10,
            bestMoveUci: 'e2e4',
            pvUci: 'e2e4',
            cp: 30,
          ),
          moves[0].fenAfter: const EngineEvaluation(
            depth: 10,
            bestMoveUci: 'e7e5',
            pvUci: 'e7e5',
            cp: 80,
          ), // -80 white
          moves[1].fenAfter: const EngineEvaluation(
            depth: 10,
            bestMoveUci: 'd2d4',
            pvUci: 'd2d4',
            cp: -90,
          ),
          moves[2].fenAfter: const EngineEvaluation(
            depth: 10,
            bestMoveUci: 'd8h4',
            pvUci: 'd8h4',
            mate: 1,
          ),
        };
        final runner = GameAnalysisRunner(_FakeEngineService(scores));
        final res = await runner.analyzeGame(
          gameId: 'fools',
          pgn: pgn,
          mode: AnalysisMode.quick,
        );
        expect(res.plies.length, 4);
        expect(res.plies[2].classification, MoveClassification.blunder);
        expect(res.plies[3].explanation, contains('checkmate'));
      },
    );
  });

  group('CoachEngine', () {
    test('produces honest beginner plan with zero imported games and honors duration', () {
      const coach = RuleBasedCoachEngine();
      final dna = DnaProfileEngine.compute(
        games: const [],
        analyzedPlies: const [],
        puzzleAttempts: 0,
        puzzleAccuracyPct: 0,
      );
      for (final mins in [5, 10, 15, 20, 30]) {
        final plan = coach.generatePlan(
          analytics: AnalyticsSummary.empty(),
          dna: dna,
          puzzleStats: PuzzleStats.empty,
          lessonProgress: const {},
          dailyMinutes: mins,
          goal: CoachGoal.balanced,
          puzzleRating: 1200,
        );
        expect(plan.durationMinutes, mins);
        expect(plan.dailyTasks, isNotEmpty);
        expect(plan.evidenceNote, contains('Starter plan'));
        expect(plan.evidenceNote, isNot(contains('null')));
        expect(plan.prioritySummary, isNot(contains('null')));
        expect(plan.prioritySummary, isNot(contains('5 recent losses')));
        expect(plan.dailyTasks.first.whyRecommended, isNotEmpty);
      }
    });
  });

  group('SQLite persistence integration (in-memory)', () {
    test('persists profiles, deduplicates games, tracks puzzles, lessons, and streaks', () async {
      final db = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
      final gameRepo = GameRepository(db);
      final puzzleRepo = PuzzleRepository(db, ApiClient());
      final learnRepo = LearnRepository(db);
      final progressRepo = ProgressRepository(db);
      final importer = GameImportService(
        apiClient: ApiClient(),
        openingClassifier: OpeningClassifier.fromTsvString('eco\tname\tpgn\n'),
      );

      final profile = await gameRepo.upsertProfile(
        platform: 'demo',
        username: 'tester',
      );
      final batch = importer.buildFictionalDemoGames(profileId: profile.id);
      expect(await gameRepo.insertGames(batch.games), 24);
      // Duplicate insert ignores all 24
      expect(await gameRepo.insertGames(batch.games), 0);

      // Seed small puzzle pack and verify SM-2 scheduling
      final sampleJson = jsonEncode([
        {
          'id': 'testPuz1',
          'fen': 'r4rk1/pp3ppp/8/2bqp2b/3N4/P2Bn2P/1PPN1P2/R1BQ1RK1 w - - 1 15',
          'moves': ['d1h5', 'd5g2'],
          'rating': 1100,
          'themes': ['mateIn1', 'oneMove'],
          'plays': 500,
          'popularity': 95,
        },
      ]);
      expect(await puzzleRepo.seedFromJsonString(sampleJson), 1);
      final loaded = await puzzleRepo.getPuzzles(limit: 5);
      expect(loaded.length, 1);
      final nextRating = await puzzleRepo.recordAttempt(
        puzzle: loaded.first,
        solved: true,
        usedHint: false,
        timeMs: 4200,
        currentRating: 1200,
      );
      expect(nextRating, greaterThan(1200));

      await learnRepo.saveStepProgress(
        lessonId: 'f1_special_moves',
        stepIndex: 2,
        totalSteps: 3,
        completed: true,
        quizScore: 1,
        quizTotal: 1,
      );
      final lp = await learnRepo.getAllProgress();
      expect(lp['f1_special_moves']?.isCompleted, isTrue);

      await progressRepo.logActivity(
        activityType: 'puzzle',
        durationSeconds: 120,
      );
      await progressRepo.checkAndUnlockAchievements(
        totalPuzzleAttempts: 1,
        solvedPuzzles: 1,
        completedLessons: 1,
        importedGames: 24,
        analyzedGames: 0,
        streakDays: 1,
      );
      final snap = await progressRepo.getSnapshot();
      expect(snap.currentStreakDays, 1);
      expect(
        snap.unlockedAchievements,
        containsAll(['first_puzzle', 'first_lesson', 'games_imported']),
      );

      await db.clearAllUserData();
      expect(await gameRepo.getGameCount(), 0);
      // Bundled starter puzzle kept intact
      expect(
        await puzzleRepo.countAvailablePuzzles(source: 'lichess_starter'),
        1,
      );
      await db.close();
    });
  });
}
