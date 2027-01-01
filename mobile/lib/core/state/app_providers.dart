import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/analyze/data/game_import_service.dart';
import '../../features/analyze/data/game_repository.dart';
import '../../features/analyze/domain/analytics_engine.dart';
import '../../features/analyze/domain/dna_profile_engine.dart';
import '../../features/coach/domain/coach_engine.dart';
import '../../features/learn/data/learn_repository.dart';
import '../../features/practice/data/puzzle_repository.dart';
import '../../features/progress/data/progress_repository.dart';
import '../../features/settings/data/backup_service.dart';
import '../../features/settings/data/settings_repository.dart';
import '../chess/opening_classifier.dart';
import '../db/app_database.dart';
import '../engine/bulk_analysis_service.dart';
import '../engine/engine_asset_manager.dart';
import '../engine/engine_models.dart';
import '../engine/engine_service.dart';
import '../models/domain_models.dart';
import '../network/api_client.dart';

/// Overridden at startup in `main.dart` (and in tests).
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError('appDatabaseProvider must be overridden');
});

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  throw UnimplementedError('settingsRepositoryProvider must be overridden');
});

final openingClassifierProvider = Provider<OpeningClassifier>((ref) {
  throw UnimplementedError('openingClassifierProvider must be overridden');
});

final apiClientProvider = Provider<ApiClient>((ref) {
  final client = ApiClient();
  ref.onDispose(client.close);
  return client;
});

final engineAssetManagerProvider = Provider<EngineAssetManager>(
  (ref) => EngineAssetManager(),
);

final engineAssetStatusProvider = FutureProvider<EngineAssetStatus>((ref) {
  ref.watch(dataVersionProvider);
  return ref.watch(engineAssetManagerProvider).checkStatus();
});

final engineServiceProvider = Provider<EngineService>((ref) {
  final engine = StockfishEngineService(
    assetManager: ref.watch(engineAssetManagerProvider),
  );
  ref.onDispose(() {
    engine.dispose();
  });
  return engine;
});

final gameRepositoryProvider = Provider<GameRepository>(
  (ref) => GameRepository(ref.watch(appDatabaseProvider)),
);

final analysisQueueRepositoryProvider = Provider<AnalysisQueueRepository>(
  (ref) => AnalysisQueueRepository(ref.watch(appDatabaseProvider)),
);

final backupServiceProvider = Provider<BackupService>(
  (ref) => BackupService(
    ref.watch(appDatabaseProvider),
    ref.watch(settingsRepositoryProvider),
  ),
);

final gameImportServiceProvider = Provider<GameImportService>(
  (ref) => GameImportService(
    apiClient: ref.watch(apiClientProvider),
    openingClassifier: ref.watch(openingClassifierProvider),
  ),
);

final puzzleRepositoryProvider = Provider<PuzzleRepository>(
  (ref) => PuzzleRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(apiClientProvider),
  ),
);

final learnRepositoryProvider = Provider<LearnRepository>(
  (ref) => LearnRepository(ref.watch(appDatabaseProvider)),
);

final progressRepositoryProvider = Provider<ProgressRepository>(
  (ref) => ProgressRepository(ref.watch(appDatabaseProvider)),
);

final coachingProvider = Provider<CoachingProvider>(
  (ref) => const RuleBasedCoachEngine(),
);

/// Settings state notifier (Riverpod 3.x compatible).
class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.watch(settingsRepositoryProvider).load();

  Future<void> update(AppSettings next) async {
    state = next;
    await ref.read(settingsRepositoryProvider).save(next);
  }

  Future<void> patch(AppSettings Function(AppSettings current) transform) =>
      update(transform(state));
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);

/// Manual refresh tick incremented whenever DB data changes (import, analysis, puzzle, lesson).
class DataVersionNotifier extends Notifier<int> {
  @override
  int build() => 0;
  void bump() => state += 1;
}

final dataVersionProvider = NotifierProvider<DataVersionNotifier, int>(
  DataVersionNotifier.new,
);

/// Foreground persistent bulk Stockfish analysis queue controller.
class BulkAnalysisNotifier extends Notifier<BulkAnalysisState> {
  late BulkAnalysisCoordinator _coordinator;

  @override
  BulkAnalysisState build() {
    _coordinator = BulkAnalysisCoordinator(
      queueRepo: ref.watch(analysisQueueRepositoryProvider),
      gameRepo: ref.watch(gameRepositoryProvider),
      engine: ref.watch(engineServiceProvider),
      onStateChanged: (next) {
        if (ref.mounted) state = next;
      },
      onGameCompleted: (_) async {
        if (!ref.mounted) return;
        await ref
            .read(progressRepositoryProvider)
            .logActivity(activityType: 'analysis', durationSeconds: 60);
        await _syncAchievementsWithRef(ref);
        if (ref.mounted) {
          ref.read(dataVersionProvider.notifier).bump();
        }
      },
    );
    Future.microtask(_coordinator.refreshFromDb);
    return const BulkAnalysisState();
  }

  Future<int> enqueueAndStart(
    List<GameRecord> games, {
    required AnalysisMode mode,
    bool forceReanalyze = false,
    bool prioritizeLosses = true,
  }) => _coordinator.enqueueAndStart(
    games,
    mode: mode,
    forceReanalyze: forceReanalyze,
    prioritizeLosses: prioritizeLosses,
  );

  Future<void> resume() => _coordinator.startOrResume();
  void pause() => _coordinator.pause();
  Future<void> cancelAndClear() => _coordinator.cancelAndClear();
  void setChargingOnly(bool v) => _coordinator.setChargingOnly(v);
  void setBatterySaver(bool v) => _coordinator.setBatterySaver(v);
}

final bulkAnalysisProvider =
    NotifierProvider<BulkAnalysisNotifier, BulkAnalysisState>(
      BulkAnalysisNotifier.new,
    );

final profilesProvider = FutureProvider<List<PlayerProfile>>((ref) async {
  ref.watch(dataVersionProvider);
  return ref.watch(gameRepositoryProvider).getProfiles();
});

final allGamesProvider = FutureProvider<List<GameRecord>>((ref) async {
  ref.watch(dataVersionProvider);
  return ref.watch(gameRepositoryProvider).getGames(limit: 2000);
});

final allAnalyzedPliesProvider = FutureProvider<List<AnalyzedPly>>((ref) async {
  ref.watch(dataVersionProvider);
  return ref.watch(gameRepositoryProvider).getAllAnalyzedPlies();
});

final analyticsSummaryProvider = FutureProvider<AnalyticsSummary>((ref) async {
  final games = await ref.watch(allGamesProvider.future);
  return AnalyticsEngine.summarize(games);
});

final puzzleStatsProvider = FutureProvider<PuzzleStats>((ref) async {
  ref.watch(dataVersionProvider);
  return ref.watch(puzzleRepositoryProvider).getStats();
});

const List<String> featuredPuzzleThemes = [
  'mateIn1',
  'mateIn2',
  'mateIn3',
  'fork',
  'pin',
  'skewer',
  'discoveredAttack',
  'doubleCheck',
  'hangingPiece',
  'deflection',
  'attraction',
  'backRankMate',
  'defensiveMove',
  'promotion',
  'endgame',
  'quietMove',
];

final puzzleThemeCountsProvider = FutureProvider<Map<String, int>>((ref) async {
  ref.watch(dataVersionProvider);
  return ref
      .watch(puzzleRepositoryProvider)
      .getThemeCounts(featuredPuzzleThemes);
});

final puzzleTotalCountProvider = FutureProvider<int>((ref) async {
  ref.watch(dataVersionProvider);
  return ref.watch(puzzleRepositoryProvider).countAvailablePuzzles();
});

final dnaProfileProvider = FutureProvider<PlayerDnaProfile>((ref) async {
  final games = await ref.watch(allGamesProvider.future);
  final plies = await ref.watch(allAnalyzedPliesProvider.future);
  final pStats = await ref.watch(puzzleStatsProvider.future);
  return DnaProfileEngine.compute(
    games: games,
    analyzedPlies: plies,
    puzzleAttempts: pStats.totalAttempts,
    puzzleAccuracyPct: pStats.accuracyPct,
  );
});

final dailyPuzzleProvider = FutureProvider<PuzzleRecord?>((ref) async {
  ref.watch(dataVersionProvider);
  return ref.watch(puzzleRepositoryProvider).getDailyPuzzle(allowNetwork: true);
});

final personalizedDailyPuzzleProvider = FutureProvider<PuzzleRecord?>((ref) async {
  ref.watch(dataVersionProvider);
  final rating = ref.watch(settingsProvider.select((s) => s.puzzleRating));
  final pStats = await ref.watch(puzzleStatsProvider.future);
  final weakThemes = pStats.themeAccuracy.entries.toList()
    ..sort((a, b) => a.value.compareTo(b.value));
  final weakKeys = weakThemes
      .where((e) => e.value < 75)
      .map((e) => e.key)
      .toList();
  return ref.watch(puzzleRepositoryProvider).getPersonalizedDailyPuzzle(
    targetRating: rating,
    weakThemes: weakKeys,
  );
});

final lessonProgressProvider =
    FutureProvider<Map<String, LessonProgressRecord>>((ref) async {
      ref.watch(dataVersionProvider);
      return ref.watch(learnRepositoryProvider).getAllProgress();
    });

final progressSnapshotProvider = FutureProvider<ProgressSnapshot>((ref) async {
  ref.watch(dataVersionProvider);
  return ref.watch(progressRepositoryProvider).getSnapshot();
});

final coachCompletedTasksProvider = FutureProvider<Set<String>>((ref) async {
  ref.watch(dataVersionProvider);
  return ref.watch(progressRepositoryProvider).getCompletedCoachTaskIds();
});

final coachPlanProvider = FutureProvider<CoachPlan>((ref) async {
  final analytics = await ref.watch(analyticsSummaryProvider.future);
  final dna = await ref.watch(dnaProfileProvider.future);
  final pStats = await ref.watch(puzzleStatsProvider.future);
  final lessons = await ref.watch(lessonProgressProvider.future);
  final profiles = await ref.watch(profilesProvider.future);
  final settings = ref.watch(settingsProvider);

  // Derive realistic player rating from newest rated game or connected profile.
  int? currentRating;
  for (final series in analytics.ratingSeriesBySpeed.values) {
    if (series.isNotEmpty) {
      final candidate = series.last.rating;
      if (currentRating == null || candidate > 0) {
        currentRating = candidate;
        break;
      }
    }
  }
  currentRating ??= profiles
      .map((p) => p.latestRating)
      .whereType<int>()
      .firstOrNull;

  return ref
      .watch(coachingProvider)
      .generatePlan(
        analytics: analytics,
        dna: dna,
        puzzleStats: pStats,
        lessonProgress: lessons,
        dailyMinutes: settings.dailyMinutes,
        goal: settings.coachGoal,
        puzzleRating: settings.puzzleRating,
        currentPlayerRating: currentRating,
      );
});

Future<void> _syncAchievementsWithRef(Ref ref) async {
  final games = await ref.read(gameRepositoryProvider).getGameCount();
  final analyzed = await ref
      .read(gameRepositoryProvider)
      .getAnalyzedGameCount();
  final pStats = await ref.read(puzzleRepositoryProvider).getStats();
  final lessons = await ref.read(learnRepositoryProvider).getAllProgress();
  final completedLessons = lessons.values.where((l) => l.isCompleted).length;
  final progress = await ref.read(progressRepositoryProvider).getSnapshot();
  await ref
      .read(progressRepositoryProvider)
      .checkAndUnlockAchievements(
        totalPuzzleAttempts: pStats.totalAttempts,
        solvedPuzzles: pStats.solvedCount,
        completedLessons: completedLessons,
        importedGames: games,
        analyzedGames: analyzed,
        streakDays: progress.currentStreakDays,
      );
}

/// Helper to unlock achievements safely after meaningful user actions.
Future<void> syncAchievements(WidgetRef ref) async {
  final games = await ref.read(gameRepositoryProvider).getGameCount();
  final analyzed = await ref
      .read(gameRepositoryProvider)
      .getAnalyzedGameCount();
  final pStats = await ref.read(puzzleRepositoryProvider).getStats();
  final lessons = await ref.read(learnRepositoryProvider).getAllProgress();
  final completedLessons = lessons.values.where((l) => l.isCompleted).length;
  final progress = await ref.read(progressRepositoryProvider).getSnapshot();
  await ref
      .read(progressRepositoryProvider)
      .checkAndUnlockAchievements(
        totalPuzzleAttempts: pStats.totalAttempts,
        solvedPuzzles: pStats.solvedCount,
        completedLessons: completedLessons,
        importedGames: games,
        analyzedGames: analyzed,
        streakDays: progress.currentStreakDays,
      );
  ref.read(dataVersionProvider.notifier).bump();
}
