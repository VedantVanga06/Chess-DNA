import 'dart:io';

import 'package:chess_dna/app.dart';
import 'package:chess_dna/core/chess/chess_utils.dart';
import 'package:chess_dna/core/chess/eval_math.dart';
import 'package:chess_dna/core/chess/opening_classifier.dart';
import 'package:chess_dna/core/db/app_database.dart';
import 'package:chess_dna/core/engine/engine_models.dart';
import 'package:chess_dna/core/network/api_client.dart';
import 'package:chess_dna/core/state/app_providers.dart';
import 'package:chess_dna/core/theme/chess_dna_theme.dart';
import 'package:chess_dna/features/analyze/data/game_import_service.dart';
import 'package:chess_dna/features/analyze/data/game_repository.dart';
import 'package:chess_dna/features/analyze/presentation/analyze_screen.dart';
import 'package:chess_dna/features/coach/presentation/coach_screen.dart';
import 'package:chess_dna/features/learn/presentation/learn_screen.dart';
import 'package:chess_dna/features/learn/presentation/lesson_player_screen.dart';
import 'package:chess_dna/features/onboarding/onboarding_screen.dart';
import 'package:chess_dna/features/practice/data/puzzle_repository.dart';
import 'package:chess_dna/features/practice/presentation/practice_screen.dart';
import 'package:chess_dna/features/practice/presentation/puzzle_solver_screen.dart';
import 'package:chess_dna/features/progress/presentation/progress_screen.dart';
import 'package:chess_dna/features/review/presentation/game_review_screen.dart';
import 'package:chess_dna/features/settings/data/settings_repository.dart';
import 'package:chess_dna/features/settings/presentation/settings_screen.dart';
import 'package:chess_dna/features/today/today_screen.dart';
import 'package:chessground/chessground.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _OfflineApiClient extends ApiClient {
  @override
  Future<http.Response> get(
    Uri uri, {
    String accept = 'application/json',
    CancelToken? cancelToken,
    Duration? timeout,
  }) async => throw const AppException('Offline in tests', code: 'offline');
}

Future<void> _loadBundledFonts() async {
  Future<void> load(String family, String path) async {
    final bytes = File(path).readAsBytesSync();
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
  }

  await load('Newsreader', 'assets/fonts/Newsreader.ttf');
  await load('PlusJakartaSans', 'assets/fonts/PlusJakartaSans.ttf');
  await load('Roboto', 'assets/fonts/PlusJakartaSans.ttf');
  await load('JetBrainsMono', 'assets/fonts/JetBrainsMono.ttf');
  const iconFontPath =
      '/opt/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  if (File(iconFontPath).existsSync()) {
    await load('MaterialIcons', iconFontPath);
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    await _loadBundledFonts();
  });

  Future<(AppDatabase, SettingsRepository, OpeningClassifier, String?)>
  seedFixture({bool withGames = true}) async {
    SharedPreferences.setMockInitialValues({
      'onboarding_done': true,
      'display_name': 'Vedant',
      'theme_mode': 'light',
      'daily_minutes': 15,
      'puzzle_rating': 1340,
    });
    final prefs = await SharedPreferences.getInstance();
    final settingsRepo = SettingsRepository(prefs);
    final db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    final buf = StringBuffer();
    for (final v in ['a', 'b', 'c', 'd', 'e']) {
      buf.writeln(File('assets/openings/$v.tsv').readAsStringSync());
    }
    final openings = OpeningClassifier.fromTsvString(buf.toString());
    final offlineApi = _OfflineApiClient();
    final puzzleRepo = PuzzleRepository(db, offlineApi);
    final samplePuzzles = File('assets/puzzles/starter_puzzles.json')
        .readAsStringSync();
    await puzzleRepo.seedFromJsonString(samplePuzzles);

    String? firstGameId;
    if (withGames) {
      final gameRepo = GameRepository(db);
      final importer = GameImportService(
        apiClient: offlineApi,
        openingClassifier: openings,
      );
      final profile = await gameRepo.upsertProfile(
        platform: 'demo',
        username: 'demo-player',
        displayName: 'Fictional Demo',
        latestRating: 1385,
        lastSyncedAt: DateTime.now(),
      );
      final batch = importer.buildFictionalDemoGames(profileId: profile.id);
      await gameRepo.insertGames(batch.games);
      firstGameId = batch.games.first.id;

      // Synthetic fixture rows solely for visual layout verification.
      for (var i = 0; i < 6; i++) {
        final g = batch.games[i];
        final moves = parsePgnMainline(g.pgn ?? '');
        final plies = <AnalyzedPly>[];
        for (var j = 0; j < moves.length; j++) {
          final m = moves[j];
          final cp =
              ((j % 3 == 0 ? 1 : -1) * (25 + j * 8)) + (i.isEven ? 60 : -40);
          final isMistake = j == 10;
          final isBlunder = j == 14;
          plies.add(
            AnalyzedPly(
              gameId: g.id,
              ply: m.ply,
              fen: m.fenAfter,
              playedUci: m.uci,
              playedSan: m.san,
              bestUci: m.uci,
              bestSan: m.san,
              evalCp: isBlunder ? -240 : cp,
              winPctBefore: 56,
              winPctAfter: isBlunder ? 24 : (isMistake ? 41 : 54),
              winPctLoss: isBlunder ? 32 : (isMistake ? 15 : 2),
              cpLoss: isBlunder ? 280 : (isMistake ? 120 : 12),
              classification: isBlunder
                  ? MoveClassification.blunder
                  : (isMistake
                        ? MoveClassification.mistake
                        : (j < 6
                              ? MoveClassification.book
                              : MoveClassification.good)),
              phase: j < 8
                  ? GamePhase.opening
                  : (j < 16 ? GamePhase.middlegame : GamePhase.endgame),
              depth: 12,
              source: 'stockfish',
              explanation: isBlunder
                  ? 'Sample blunder fixture for screenshot verification.'
                  : 'Follows opening development plan cleanly.',
              clockSeconds: 580.0 - j * 15.0,
            ),
          );
        }
        await gameRepo.saveGameAnalysis(
          GameAnalysisResult(
            gameId: g.id,
            plies: plies,
            depth: 12,
            mode: AnalysisMode.standard,
            whiteAccuracy: 76.5 + i * 2,
            blackAccuracy: 71.2 + i * 1.5,
          ),
          playerColor: g.playerColor,
        );
      }

      final pz = await puzzleRepo.getPuzzles(limit: 12);
      for (var i = 0; i < pz.length; i++) {
        await puzzleRepo.recordAttempt(
          puzzle: pz[i],
          solved: i % 4 != 0,
          usedHint: false,
          timeMs: 6400 + i * 300,
          currentRating: 1320 + i * 4,
        );
      }

      final now = DateTime.now();
      for (var d = 0; d < 5; d++) {
        final dt = now.subtract(Duration(days: d));
        final dk =
            '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
        await db.raw.insert('training_logs', {
          'activity_type': d.isEven ? 'puzzle' : 'lesson',
          'duration_seconds': 360,
          'completed_at': dt.millisecondsSinceEpoch,
          'day_key': dk,
        });
      }
    }
    return (db, settingsRepo, openings, firstGameId);
  }

  Future<void> pumpRealAsync(WidgetTester tester, {int cycles = 6}) async {
    for (var i = 0; i < cycles; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> capture(
    WidgetTester tester,
    Widget child, {
    required String name,
    required AppDatabase db,
    required SettingsRepository settingsRepo,
    required OpeningClassifier openings,
    Size size = const Size(390, 844),
    bool dark = false,
    bool warmPieces = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;

    if (warmPieces) {
      await tester.runAsync(
        () => ChessgroundImages.instance.loadAll(PieceSet.staunty.assets),
      );
    }

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          settingsRepositoryProvider.overrideWithValue(settingsRepo),
          openingClassifierProvider.overrideWithValue(openings),
          apiClientProvider.overrideWithValue(_OfflineApiClient()),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ChessDnaTheme.light(),
          darkTheme: ChessDnaTheme.dark(),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          home: child,
        ),
      ),
    );
    await pumpRealAsync(tester, cycles: warmPieces ? 10 : 7);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets(
    'capture key screens (light, dark, empty, compact 320dp)',
    timeout: const Timeout(Duration(seconds: 90)),
    (tester) async {
      if (!autoUpdateGoldenFiles && !Directory('test/goldens').existsSync()) {
        return;
      }

      // Warm piece images once outside the database fixture loop.
      final (db, settingsRepo, openings, firstGameId) =
          await tester.runAsync(() => seedFixture(withGames: true)) ??
          (throw StateError('seedFixture failed'));

      await capture(
        tester,
        const OnboardingScreen(),
        name: 'onboarding_light',
        db: db,
        settingsRepo: settingsRepo,
        openings: openings,
      );
      await capture(
        tester,
        const TodayScreen(),
        name: 'today_light',
        db: db,
        settingsRepo: settingsRepo,
        openings: openings,
        warmPieces: true,
      );
      await capture(
        tester,
        const TodayScreen(),
        name: 'today_dark',
        db: db,
        settingsRepo: settingsRepo,
        openings: openings,
        dark: true,
      );
      await capture(
        tester,
        const AnalyzeScreen(initialTab: 'overview'),
        name: 'analyze_overview_light',
        db: db,
        settingsRepo: settingsRepo,
        openings: openings,
      );
      await capture(
        tester,
        const AnalyzeScreen(initialTab: 'dna'),
        name: 'analyze_dna_light',
        db: db,
        settingsRepo: settingsRepo,
        openings: openings,
      );
      await capture(
        tester,
        const AnalyzeScreen(initialTab: 'openings'),
        name: 'analyze_openings_light',
        db: db,
        settingsRepo: settingsRepo,
        openings: openings,
      );
      await capture(
        tester,
        const AnalyzeScreen(initialTab: 'games'),
        name: 'analyze_games_light',
        db: db,
        settingsRepo: settingsRepo,
        openings: openings,
      );
      await capture(
        tester,
        const AnalyzeScreen(initialTab: 'overview'),
        name: 'analyze_overview_dark',
        db: db,
        settingsRepo: settingsRepo,
        openings: openings,
        dark: true,
      );
      if (firstGameId != null) {
        await capture(
          tester,
          GameReviewScreen(gameId: firstGameId),
          name: 'game_review_light',
          db: db,
          settingsRepo: settingsRepo,
          openings: openings,
        );
        await capture(
          tester,
          GameReviewScreen(gameId: firstGameId),
          name: 'game_review_dark',
          db: db,
          settingsRepo: settingsRepo,
          openings: openings,
          dark: true,
        );
      }
      await capture(
        tester,
        const PracticeScreen(),
        name: 'practice_light',
        db: db,
        settingsRepo: settingsRepo,
        openings: openings,
      );
      await capture(
        tester,
        const PuzzleSolverScreen(mode: 'adaptive'),
        name: 'puzzle_solver_light',
        db: db,
        settingsRepo: settingsRepo,
        openings: openings,
      );
      await capture(
        tester,
        const LearnScreen(),
        name: 'learn_light',
        db: db,
        settingsRepo: settingsRepo,
        openings: openings,
      );
      await capture(
        tester,
        const LessonPlayerScreen(lessonId: 't1_forks'),
        name: 'lesson_player_light',
        db: db,
        settingsRepo: settingsRepo,
        openings: openings,
      );
      await capture(
        tester,
        const CoachScreen(),
        name: 'coach_light',
        db: db,
        settingsRepo: settingsRepo,
        openings: openings,
      );
      await capture(
        tester,
        const CoachScreen(),
        name: 'coach_dark',
        db: db,
        settingsRepo: settingsRepo,
        openings: openings,
        dark: true,
      );
      await capture(
        tester,
        const ProgressScreen(),
        name: 'progress_light',
        db: db,
        settingsRepo: settingsRepo,
        openings: openings,
      );
      await capture(
        tester,
        const SettingsScreen(),
        name: 'settings_light',
        db: db,
        settingsRepo: settingsRepo,
        openings: openings,
      );
      await capture(
        tester,
        const TodayScreen(),
        name: 'today_compact_320',
        db: db,
        settingsRepo: settingsRepo,
        openings: openings,
        size: const Size(320, 640),
      );

      await tester.runAsync(() => db.close());

      final (emptyDb, emptySettings, emptyOpenings, _) =
          await tester.runAsync(() => seedFixture(withGames: false)) ??
          (throw StateError('empty seedFixture failed'));
      await capture(
        tester,
        const AnalyzeScreen(),
        name: 'analyze_empty_light',
        db: emptyDb,
        settingsRepo: emptySettings,
        openings: emptyOpenings,
      );
      await tester.runAsync(() => emptyDb.close());

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
  );

  testWidgets(
    'smoke-test full ChessDnaApp 5-tab navigation at 360x800',
    timeout: const Timeout(Duration(seconds: 60)),
    (tester) async {
      final (db, settingsRepo, openings, _) =
          await tester.runAsync(() => seedFixture(withGames: true)) ??
          (throw StateError('seedFixture failed'));
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            settingsRepositoryProvider.overrideWithValue(settingsRepo),
            openingClassifierProvider.overrideWithValue(openings),
            apiClientProvider.overrideWithValue(_OfflineApiClient()),
          ],
          child: const ChessDnaApp(initialOnboardingDone: true),
        ),
      );
      await pumpRealAsync(tester, cycles: 6);
      for (final label in ['Analyze', 'Practice', 'Learn', 'Coach', 'Today']) {
        await tester.tap(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text(label),
          ),
        );
        await pumpRealAsync(tester, cycles: 4);
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      await tester.runAsync(() => db.close());
    },
  );
}
