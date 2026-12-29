import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/routing/app_router.dart';
import 'core/state/app_providers.dart';
import 'core/theme/chess_dna_theme.dart';

class ChessDnaApp extends ConsumerStatefulWidget {
  const ChessDnaApp({super.key, this.initialOnboardingDone});
  final bool? initialOnboardingDone;

  @override
  ConsumerState<ChessDnaApp> createState() => _ChessDnaAppState();
}

class _ChessDnaAppState extends ConsumerState<ChessDnaApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    final done =
        widget.initialOnboardingDone ??
        ref.read(settingsProvider).onboardingCompleted;
    _router = createAppRouter(onboardingCompleted: done);
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    return MaterialApp.router(
      title: 'Chess DNA',
      debugShowCheckedModeBanner: false,
      theme: ChessDnaTheme.light(),
      darkTheme: ChessDnaTheme.dark(),
      themeMode: settings.themeMode,
      routerConfig: _router,
    );
  }
}
