import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'core/routing/app_router.dart';
import 'core/state/app_providers.dart';
import 'core/theme/chess_dna_theme.dart';

class ChessDnaApp extends ConsumerStatefulWidget {
  const ChessDnaApp({super.key, this.initialOnboardingDone});
  final bool? initialOnboardingDone;

  @override
  ConsumerState<ChessDnaApp> createState() => _ChessDnaAppState();
}

class _ChessDnaAppState extends ConsumerState<ChessDnaApp>
    with WidgetsBindingObserver {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    final done =
        widget.initialOnboardingDone ??
        ref.read(settingsProvider).onboardingCompleted;
    _router = createAppRouter(onboardingCompleted: done);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Respect Android background limits: pause foreground bulk engine queue when app backgrounds.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      final bulk = ref.read(bulkAnalysisProvider);
      if (bulk.isRunning) {
        ref.read(bulkAnalysisProvider.notifier).pause();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final platformDark =
        MediaQuery.maybePlatformBrightnessOf(context) == Brightness.dark;
    final isDark =
        settings.themeMode == ThemeMode.dark ||
        (settings.themeMode == ThemeMode.system && platformDark);

    final overlay = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: isDark
          ? Brightness.light
          : Brightness.dark,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlay,
      child: MaterialApp.router(
        title: 'Chess DNA',
        debugShowCheckedModeBanner: false,
        theme: ChessDnaTheme.light(),
        darkTheme: ChessDnaTheme.dark(),
        themeMode: settings.themeMode,
        routerConfig: _router,
      ),
    );
  }
}
