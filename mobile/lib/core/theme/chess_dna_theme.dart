import 'package:material_ui/material_ui.dart';

/// Semantic color tokens for Chess DNA ("Warm Ivory Scorebook" / "Midnight Study").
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
    canvas: Color(0xFFF6F3EC),
    surface: Color(0xFFFFFEFB),
    surfaceMuted: Color(0xFFECE7DC),
    primary: Color(0xFF1B4332),
    primarySoft: Color(0xFFDCE8E1),
    onPrimary: Color(0xFFFAF8F2),
    accent: Color(0xFFB07D2B),
    accentSoft: Color(0xFFF3EAD6),
    ink: Color(0xFF1C211F),
    inkSecondary: Color(0xFF4A534E),
    inkMuted: Color(0xFF6B746E),
    border: Color(0xFFDBD4C5),
    win: Color(0xFF2A6F4E),
    draw: Color(0xFF6C7570),
    loss: Color(0xFFA63232),
    brilliant: Color(0xFF1B6E78),
    inaccuracy: Color(0xFFA97B0E),
    mistake: Color(0xFFC46421),
    blunder: Color(0xFFA63232),
    boardLight: Color(0xFFEDE7D5),
    boardDark: Color(0xFF567A62),
    heroStart: Color(0xFF183B2C),
    heroEnd: Color(0xFF24523E),
  );

  static const dark = ChessDnaPalette(
    canvas: Color(0xFF121614),
    surface: Color(0xFF1A201D),
    surfaceMuted: Color(0xFF232B27),
    primary: Color(0xFF5BA882),
    primarySoft: Color(0xFF1E372B),
    onPrimary: Color(0xFF0E1511),
    accent: Color(0xFFD4A44C),
    accentSoft: Color(0xFF33291A),
    ink: Color(0xFFF0EDE6),
    inkSecondary: Color(0xFFB8C0BB),
    inkMuted: Color(0xFF8B948F),
    border: Color(0xFF2B3530),
    win: Color(0xFF5EB589),
    draw: Color(0xFF939C97),
    loss: Color(0xFFE07575),
    brilliant: Color(0xFF57B4BF),
    inaccuracy: Color(0xFFDAB44B),
    mistake: Color(0xFFE58C4E),
    blunder: Color(0xFFE06E6E),
    boardLight: Color(0xFFD9D3C3),
    boardDark: Color(0xFF476953),
    heroStart: Color(0xFF1B3529),
    heroEnd: Color(0xFF244636),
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
  }) {
    return ChessDnaPalette(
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
  }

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

    TextStyle serif(
      double size,
      FontWeight weight,
      double height,
      double letterSpacing,
    ) => TextStyle(
      fontFamily: displayFont,
      fontSize: size,
      fontWeight: weight,
      height: height,
      letterSpacing: letterSpacing,
      color: p.ink,
      fontVariations: [FontVariation('wght', weight.value.toDouble())],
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

    final textTheme = TextTheme(
      displaySmall: serif(32, FontWeight.w600, 1.12, -0.6),
      headlineMedium: serif(26, FontWeight.w600, 1.18, -0.4),
      headlineSmall: serif(22, FontWeight.w600, 1.22, -0.3),
      titleLarge: serif(19, FontWeight.w600, 1.25, -0.2),
      titleMedium: sans(15.5, FontWeight.w600, 1.32),
      titleSmall: sans(13.5, FontWeight.w600, 1.32, color: p.inkSecondary),
      bodyLarge: sans(15, FontWeight.w400, 1.5),
      bodyMedium: sans(13.5, FontWeight.w400, 1.48, color: p.inkSecondary),
      bodySmall: sans(12, FontWeight.w400, 1.42, color: p.inkMuted),
      labelLarge: sans(
        14,
        FontWeight.w600,
        1.2,
        letterSpacing: 0.1,
        tabular: true,
      ),
      labelMedium: sans(
        12,
        FontWeight.w600,
        1.2,
        letterSpacing: 0.2,
        tabular: true,
      ),
      labelSmall: sans(
        11,
        FontWeight.w600,
        1.15,
        letterSpacing: 0.45,
        color: p.inkMuted,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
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
        titleTextStyle: serif(22, FontWeight.w600, 1.2, -0.3),
      ),
      cardTheme: CardThemeData(
        color: p.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: p.border),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: p.onPrimary,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: sans(14.5, FontWeight.w600, 1.1, color: p.onPrimary),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.primary,
          side: BorderSide(color: p.border),
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: sans(14, FontWeight.w600, 1.1, color: p.primary),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.primary,
          minimumSize: const Size(48, 44),
          textStyle: sans(13.5, FontWeight.w600, 1.1, color: p.primary),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.primary, width: 1.5),
        ),
        labelStyle: sans(13.5, FontWeight.w500, 1.2, color: p.inkSecondary),
        hintStyle: sans(13.5, FontWeight.w400, 1.2, color: p.inkMuted),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.surfaceMuted,
        selectedColor: p.primarySoft,
        side: BorderSide(color: p.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        labelStyle: sans(12.5, FontWeight.w600, 1.15, color: p.ink),
        secondaryLabelStyle: sans(
          12.5,
          FontWeight.w600,
          1.15,
          color: p.primary,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.surface,
        indicatorColor: p.primarySoft,
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return sans(
            11.5,
            selected ? FontWeight.w700 : FontWeight.w500,
            1.1,
            color: selected ? p.primary : p.inkMuted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? p.primary : p.inkMuted,
            size: 23,
          );
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: brightness == Brightness.light
            ? const Color(0xFF1E2924)
            : const Color(0xFF28342E),
        contentTextStyle: sans(
          13.5,
          FontWeight.w500,
          1.35,
          color: const Color(0xFFF6F3EC),
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.primary,
        linearTrackColor: p.surfaceMuted,
      ),
    );
  }
}
