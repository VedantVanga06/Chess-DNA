import 'package:material_ui/material_ui.dart';

/// Semantic color tokens for Chess DNA V0.2 ("Alabaster & Forest" / "Obsidian Pine").
@immutable
class ChessDnaPalette extends ThemeExtension<ChessDnaPalette> {
  const ChessDnaPalette({
    required this.canvas,
    required this.surface,
    required this.surfaceMuted,
    required this.primary,
    required this.primarySoft,
    required this.onPrimary,
    required this.accent,
    required this.accentSoft,
    required this.ink,
    required this.inkSecondary,
    required this.inkMuted,
    required this.border,
    required this.win,
    required this.draw,
    required this.loss,
    required this.brilliant,
    required this.inaccuracy,
    required this.mistake,
    required this.blunder,
    required this.boardLight,
    required this.boardDark,
    required this.heroStart,
    required this.heroEnd,
  });

  final Color canvas;
  final Color surface;
  final Color surfaceMuted;
  final Color primary;
  final Color primarySoft;
  final Color onPrimary;
  final Color accent;
  final Color accentSoft;
  final Color ink;
  final Color inkSecondary;
  final Color inkMuted;
  final Color border;
  final Color win;
  final Color draw;
  final Color loss;
  final Color brilliant;
  final Color inaccuracy;
  final Color mistake;
  final Color blunder;
  final Color boardLight;
  final Color boardDark;
  final Color heroStart;
  final Color heroEnd;

  static const light = ChessDnaPalette(
    canvas: Color(0xFFF5F3EE),
    surface: Color(0xFFFFFFFF),
    surfaceMuted: Color(0xFFEAE6DC),
    primary: Color(0xFF143D2C),
    primarySoft: Color(0xFFDDE8E2),
    onPrimary: Color(0xFFFAF9F5),
    accent: Color(0xFFB37D24),
    accentSoft: Color(0xFFF4EAD6),
    ink: Color(0xFF141917),
    inkSecondary: Color(0xFF47524D),
    inkMuted: Color(0xFF636F69),
    border: Color(0xFFDDD7CA),
    win: Color(0xFF1F6F4A),
    draw: Color(0xFF6E7772),
    loss: Color(0xFFB23434),
    brilliant: Color(0xFF156E78),
    inaccuracy: Color(0xFFA6760A),
    mistake: Color(0xFFC55E1C),
    blunder: Color(0xFFB23434),
    boardLight: Color(0xFFECE7D8),
    boardDark: Color(0xFF4E755B),
    heroStart: Color(0xFF123627),
    heroEnd: Color(0xFF1F4E3A),
  );

  static const dark = ChessDnaPalette(
    canvas: Color(0xFF0E1210),
    surface: Color(0xFF161C19),
    surfaceMuted: Color(0xFF202824),
    primary: Color(0xFF62B88D),
    primarySoft: Color(0xFF1A3227),
    onPrimary: Color(0xFF0B1410),
    accent: Color(0xFFDFB059),
    accentSoft: Color(0xFF302617),
    ink: Color(0xFFF2F0EA),
    inkSecondary: Color(0xFFABB5B0),
    inkMuted: Color(0xFF818D87),
    border: Color(0xFF27312C),
    win: Color(0xFF5DC090),
    draw: Color(0xFF919B95),
    loss: Color(0xFFE57474),
    brilliant: Color(0xFF57BAC6),
    inaccuracy: Color(0xFFE0B851),
    mistake: Color(0xFFE89050),
    blunder: Color(0xFFE56F6F),
    boardLight: Color(0xFFD7D2C3),
    boardDark: Color(0xFF466952),
    heroStart: Color(0xFF162C22),
    heroEnd: Color(0xFF203D30),
  );

  @override
  ChessDnaPalette copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceMuted,
    Color? primary,
    Color? primarySoft,
    Color? onPrimary,
    Color? accent,
    Color? accentSoft,
    Color? ink,
    Color? inkSecondary,
    Color? inkMuted,
    Color? border,
    Color? win,
    Color? draw,
    Color? loss,
    Color? brilliant,
    Color? inaccuracy,
    Color? mistake,
    Color? blunder,
    Color? boardLight,
    Color? boardDark,
    Color? heroStart,
    Color? heroEnd,
  }) => ChessDnaPalette(
    canvas: canvas ?? this.canvas,
    surface: surface ?? this.surface,
    surfaceMuted: surfaceMuted ?? this.surfaceMuted,
    primary: primary ?? this.primary,
    primarySoft: primarySoft ?? this.primarySoft,
    onPrimary: onPrimary ?? this.onPrimary,
    accent: accent ?? this.accent,
    accentSoft: accentSoft ?? this.accentSoft,
    ink: ink ?? this.ink,
    inkSecondary: inkSecondary ?? this.inkSecondary,
    inkMuted: inkMuted ?? this.inkMuted,
    border: border ?? this.border,
    win: win ?? this.win,
    draw: draw ?? this.draw,
    loss: loss ?? this.loss,
    brilliant: brilliant ?? this.brilliant,
    inaccuracy: inaccuracy ?? this.inaccuracy,
    mistake: mistake ?? this.mistake,
    blunder: blunder ?? this.blunder,
    boardLight: boardLight ?? this.boardLight,
    boardDark: boardDark ?? this.boardDark,
    heroStart: heroStart ?? this.heroStart,
    heroEnd: heroEnd ?? this.heroEnd,
  );

  @override
  ChessDnaPalette lerp(ThemeExtension<ChessDnaPalette>? other, double t) {
    if (other is! ChessDnaPalette) return this;
    return ChessDnaPalette(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceMuted: Color.lerp(surfaceMuted, other.surfaceMuted, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkSecondary: Color.lerp(inkSecondary, other.inkSecondary, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      border: Color.lerp(border, other.border, t)!,
      win: Color.lerp(win, other.win, t)!,
      draw: Color.lerp(draw, other.draw, t)!,
      loss: Color.lerp(loss, other.loss, t)!,
      brilliant: Color.lerp(brilliant, other.brilliant, t)!,
      inaccuracy: Color.lerp(inaccuracy, other.inaccuracy, t)!,
      mistake: Color.lerp(mistake, other.mistake, t)!,
      blunder: Color.lerp(blunder, other.blunder, t)!,
      boardLight: Color.lerp(boardLight, other.boardLight, t)!,
      boardDark: Color.lerp(boardDark, other.boardDark, t)!,
      heroStart: Color.lerp(heroStart, other.heroStart, t)!,
      heroEnd: Color.lerp(heroEnd, other.heroEnd, t)!,
    );
  }
}

extension ChessDnaThemeX on BuildContext {
  ChessDnaPalette get dna =>
      Theme.of(this).extension<ChessDnaPalette>() ?? ChessDnaPalette.light;
  TextTheme get textStyles => Theme.of(this).textTheme;
}

class ChessDnaTheme {
  ChessDnaTheme._();

  static const String displayFont = 'Newsreader';
  static const String bodyFont = 'PlusJakartaSans';
  static const String monoFont = 'JetBrainsMono';

  static ThemeData light() => _build(Brightness.light, ChessDnaPalette.light);
  static ThemeData dark() => _build(Brightness.dark, ChessDnaPalette.dark);

  /// Reserved sparingly for brand identity moments (wordmark, onboarding headline, quotes).
  static TextStyle editorial({
    double fontSize = 22,
    FontWeight fontWeight = FontWeight.w600,
    Color? color,
    double letterSpacing = -0.35,
    double height = 1.16,
  }) => TextStyle(
    fontFamily: displayFont,
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    height: height,
    letterSpacing: letterSpacing,
    fontVariations: [FontVariation('wght', fontWeight.value.toDouble())],
  );

  static TextStyle mono({
    double fontSize = 13,
    FontWeight fontWeight = FontWeight.w500,
    Color? color,
  }) => TextStyle(
    fontFamily: monoFont,
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    fontFeatures: const [FontFeature.tabularFigures()],
    fontVariations: [FontVariation('wght', fontWeight.value.toDouble())],
  );

  static ThemeData _build(Brightness brightness, ChessDnaPalette p) {
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: p.primary,
      onPrimary: p.onPrimary,
      primaryContainer: p.primarySoft,
      onPrimaryContainer: p.ink,
      secondary: p.accent,
      onSecondary: brightness == Brightness.light
          ? Colors.white
          : const Color(0xFF1A140A),
      secondaryContainer: p.accentSoft,
      onSecondaryContainer: p.ink,
      error: p.loss,
      onError: Colors.white,
      surface: p.surface,
      onSurface: p.ink,
      onSurfaceVariant: p.inkSecondary,
      outline: p.border,
      outlineVariant: p.border,
      surfaceContainerHighest: p.surfaceMuted,
      surfaceContainerLow: p.canvas,
    );

    TextStyle sans(
      double size,
      FontWeight weight,
      double height, {
      Color? color,
      double letterSpacing = 0,
      bool tabular = false,
    }) => TextStyle(
      fontFamily: bodyFont,
      fontSize: size,
      fontWeight: weight,
      height: height,
      letterSpacing: letterSpacing,
      color: color ?? p.ink,
      fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
      fontVariations: [FontVariation('wght', weight.value.toDouble())],
    );

    // Modern geometric sans across all UI & headings; serif reserved strictly via editorial().
    final textTheme = TextTheme(
      displaySmall: sans(30, FontWeight.w700, 1.12, letterSpacing: -0.7, tabular: true),
      headlineMedium: sans(23, FontWeight.w700, 1.18, letterSpacing: -0.45, tabular: true),
      headlineSmall: sans(19.5, FontWeight.w700, 1.22, letterSpacing: -0.35, tabular: true),
      titleLarge: sans(16.5, FontWeight.w700, 1.24, letterSpacing: -0.25, tabular: true),
      titleMedium: sans(14.5, FontWeight.w600, 1.28, letterSpacing: -0.1),
      titleSmall: sans(12.5, FontWeight.w600, 1.28, color: p.inkSecondary),
      bodyLarge: sans(14.5, FontWeight.w400, 1.44),
      bodyMedium: sans(13, FontWeight.w400, 1.42, color: p.inkSecondary),
      bodySmall: sans(11.5, FontWeight.w400, 1.35, color: p.inkMuted),
      labelLarge: sans(13.5, FontWeight.w600, 1.15, letterSpacing: 0.0, tabular: true),
      labelMedium: sans(11.5, FontWeight.w600, 1.15, letterSpacing: 0.1, tabular: true),
      labelSmall: sans(
        10.5,
        FontWeight.w700,
        1.15,
        letterSpacing: 0.5,
        color: p.inkMuted,
        tabular: true,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: bodyFont,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: p.canvas,
      canvasColor: p.canvas,
      textTheme: textTheme,
      extensions: [p],
      dividerColor: p.border,
      dividerTheme: DividerThemeData(color: p.border, thickness: 1, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: p.canvas,
        foregroundColor: p.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: 50,
        titleTextStyle: sans(19, FontWeight.w700, 1.18, letterSpacing: -0.35),
      ),
      cardTheme: CardThemeData(
        color: p.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: p.border),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: p.onPrimary,
          minimumSize: const Size(48, 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: sans(13.5, FontWeight.w600, 1.1, color: p.onPrimary),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.ink,
          side: BorderSide(color: p.border),
          minimumSize: const Size(48, 44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: sans(13, FontWeight.w600, 1.1, color: p.ink),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.primary,
          minimumSize: const Size(44, 38),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          textStyle: sans(13, FontWeight.w600, 1.1, color: p.primary),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          visualDensity: VisualDensity.compact,
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          side: WidgetStatePropertyAll(BorderSide(color: p.border)),
          textStyle: WidgetStatePropertyAll(sans(12.5, FontWeight.w600, 1.1)),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? p.primarySoft
                : p.surface,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? p.primary
                : p.inkSecondary,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: p.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: p.primary, width: 1.5),
        ),
        labelStyle: sans(13, FontWeight.w500, 1.2, color: p.inkSecondary),
        hintStyle: sans(13, FontWeight.w400, 1.2, color: p.inkMuted),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.surfaceMuted,
        selectedColor: p.primarySoft,
        side: BorderSide(color: p.border.withValues(alpha: 0.7)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        labelStyle: sans(12, FontWeight.w600, 1.15, color: p.inkSecondary),
        secondaryLabelStyle: sans(12, FontWeight.w700, 1.15, color: p.primary),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        showCheckmark: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.surface,
        indicatorColor: p.primarySoft,
        elevation: 0,
        height: 62,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return sans(
            11,
            selected ? FontWeight.w700 : FontWeight.w500,
            1.1,
            color: selected ? p.primary : p.inkMuted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? p.primary : p.inkMuted,
            size: 22,
          );
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: brightness == Brightness.light
            ? const Color(0xFF16211C)
            : const Color(0xFF25322C),
        contentTextStyle: sans(
          13,
          FontWeight.w500,
          1.35,
          color: const Color(0xFFF5F3EE),
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.primary,
        linearTrackColor: p.surfaceMuted,
      ),
    );
  }
}
