import 'package:chessground/chessground.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/chess/opening_classifier.dart';
import 'core/db/app_database.dart';
import 'core/network/api_client.dart';
import 'core/state/app_providers.dart';
import 'features/practice/data/puzzle_repository.dart';
import 'features/settings/data/settings_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize local persistence, preferences, and bundled CC0 chess datasets offline.
  final prefs = await SharedPreferences.getInstance();
  final settingsRepo = SettingsRepository(prefs);
  final db = await AppDatabase.open();
  final openingClassifier = await OpeningClassifier.loadFromAssets();
  final apiClient = ApiClient();
  final puzzleRepo = PuzzleRepository(db, apiClient);

  // Seed 806 curated CC0 Lichess puzzles on first launch (fast no-op thereafter).
  await puzzleRepo.ensureStarterPackSeeded();

  // Warm piece images for crisp first-frame chessboard rendering.
  final initialSettings = settingsRepo.load();
  await ChessgroundImages.instance.loadAll(
    PieceSet.values
        .firstWhere(
          (p) => p.name == initialSettings.pieceSetName,
          orElse: () => PieceSet.staunty,
        )
        .assets,
  );

  runApp(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        settingsRepositoryProvider.overrideWithValue(settingsRepo),
        openingClassifierProvider.overrideWithValue(openingClassifier),
        apiClientProvider.overrideWithValue(apiClient),
      ],
      child: ChessDnaApp(
        initialOnboardingDone: initialSettings.onboardingCompleted,
      ),
    ),
  );
}
