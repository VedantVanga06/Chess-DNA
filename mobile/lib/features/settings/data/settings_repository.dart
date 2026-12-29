import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/engine/engine_models.dart';
import '../../../core/theme/board_themes.dart';
import '../../coach/domain/coach_engine.dart';

@immutable
class AppSettings {
  const AppSettings({
    this.onboardingCompleted = false,
    this.playerDisplayName = '',
    this.themeMode = ThemeMode.system,
    this.boardTheme = AppBoardTheme.forest,
    this.pieceSetName = 'staunty',
    this.soundEnabled = true,
    this.hapticsEnabled = true,
    this.dailyMinutes = 15,
    this.coachGoal = CoachGoal.balanced,
    this.puzzleRating = 1200,
    this.analysisMode = AnalysisMode.quick,
    this.reminderEnabled = false,
    this.reminderHour = 19,
  });

  final bool onboardingCompleted;
  final String playerDisplayName;
  final ThemeMode themeMode;
  final AppBoardTheme boardTheme;
  final String pieceSetName;
  final bool soundEnabled;
  final bool hapticsEnabled;
  final int dailyMinutes;
  final CoachGoal coachGoal;
  final int puzzleRating;
  final AnalysisMode analysisMode;
  final bool reminderEnabled;
  final int reminderHour;

  AppSettings copyWith({
    bool? onboardingCompleted,
    String? playerDisplayName,
    ThemeMode? themeMode,
    AppBoardTheme? boardTheme,
    String? pieceSetName,
    bool? soundEnabled,
    bool? hapticsEnabled,
    int? dailyMinutes,
    CoachGoal? coachGoal,
    int? puzzleRating,
    AnalysisMode? analysisMode,
    bool? reminderEnabled,
    int? reminderHour,
  }) => AppSettings(
    onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
    playerDisplayName: playerDisplayName ?? this.playerDisplayName,
    themeMode: themeMode ?? this.themeMode,
    boardTheme: boardTheme ?? this.boardTheme,
    pieceSetName: pieceSetName ?? this.pieceSetName,
    soundEnabled: soundEnabled ?? this.soundEnabled,
    hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
    dailyMinutes: dailyMinutes ?? this.dailyMinutes,
    coachGoal: coachGoal ?? this.coachGoal,
    puzzleRating: puzzleRating ?? this.puzzleRating,
    analysisMode: analysisMode ?? this.analysisMode,
    reminderEnabled: reminderEnabled ?? this.reminderEnabled,
    reminderHour: reminderHour ?? this.reminderHour,
  );
}

class SettingsRepository {
  SettingsRepository(this._prefs);
  final SharedPreferences _prefs;

  AppSettings load() {
    final tm = _prefs.getString('theme_mode');
    final mode = switch (tm) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    return AppSettings(
      onboardingCompleted: _prefs.getBool('onboarding_done') ?? false,
      playerDisplayName: _prefs.getString('display_name') ?? '',
      themeMode: mode,
      boardTheme: AppBoardTheme.fromName(_prefs.getString('board_theme')),
      pieceSetName: _prefs.getString('piece_set') ?? 'staunty',
      soundEnabled: _prefs.getBool('sound_enabled') ?? true,
      hapticsEnabled: _prefs.getBool('haptics_enabled') ?? true,
      dailyMinutes: _prefs.getInt('daily_minutes') ?? 15,
      coachGoal: CoachGoal.fromName(_prefs.getString('coach_goal')),
      puzzleRating: _prefs.getInt('puzzle_rating') ?? 1200,
      analysisMode: AnalysisMode.fromName(_prefs.getString('analysis_mode')),
      reminderEnabled: _prefs.getBool('reminder_enabled') ?? false,
      reminderHour: _prefs.getInt('reminder_hour') ?? 19,
    );
  }

  Future<void> save(AppSettings s) async {
    await _prefs.setBool('onboarding_done', s.onboardingCompleted);
    await _prefs.setString('display_name', s.playerDisplayName);
    await _prefs.setString('theme_mode', s.themeMode.name);
    await _prefs.setString('board_theme', s.boardTheme.name);
    await _prefs.setString('piece_set', s.pieceSetName);
    await _prefs.setBool('sound_enabled', s.soundEnabled);
    await _prefs.setBool('haptics_enabled', s.hapticsEnabled);
    await _prefs.setInt('daily_minutes', s.dailyMinutes);
    await _prefs.setString('coach_goal', s.coachGoal.name);
    await _prefs.setInt('puzzle_rating', s.puzzleRating);
    await _prefs.setString('analysis_mode', s.analysisMode.name);
    await _prefs.setBool('reminder_enabled', s.reminderEnabled);
    await _prefs.setInt('reminder_hour', s.reminderHour);
  }
}
