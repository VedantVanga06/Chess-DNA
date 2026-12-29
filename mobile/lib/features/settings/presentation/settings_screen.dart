import 'dart:convert';

import 'package:chessground/chessground.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/engine/engine_models.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/board_themes.dart';
import '../../../core/theme/chess_dna_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../analyze/domain/analytics_engine.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dna = context.dna;
    final s = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          const EyebrowLabel('Account & progress'),
          const SizedBox(height: 8),
          DnaSurface(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                    Icons.people_outline_rounded,
                    color: dna.primary,
                  ),
                  title: const Text('Connected accounts'),
                  subtitle: const Text('Chess.com, Lichess & local imports'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/profile'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(
                    Icons.calendar_today_outlined,
                    color: dna.primary,
                  ),
                  title: const Text('Progress & achievements'),
                  subtitle: const Text('Streaks, 12-week heatmap & badges'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/progress'),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          const EyebrowLabel('Appearance & board'),
          const SizedBox(height: 8),
          DnaSurface(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('App theme', style: context.textStyles.titleSmall),
                const SizedBox(height: 8),
                SegmentedButton<ThemeMode>(
                  segments: const [
                    ButtonSegment(
                      value: ThemeMode.system,
                      label: Text('System'),
                    ),
                    ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                    ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                  ],
                  selected: {s.themeMode},
                  onSelectionChanged: (v) =>
                      notifier.patch((c) => c.copyWith(themeMode: v.first)),
                ),
                const SizedBox(height: 14),
                Text('Board palette', style: context.textStyles.titleSmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: AppBoardTheme.values.map((t) {
                    return ChoiceChip(
                      label: Text(t.label),
                      selected: s.boardTheme == t,
                      onSelected: (_) =>
                          notifier.patch((c) => c.copyWith(boardTheme: t)),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                Text('Piece set', style: context.textStyles.titleSmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: appPieceSets.map((PieceSet p) {
                    return ChoiceChip(
                      label: Text(p.label),
                      selected: s.pieceSetName == p.name,
                      onSelected: (_) => notifier.patch(
                        (c) => c.copyWith(pieceSetName: p.name),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: s.hapticsEnabled,
                  onChanged: (v) =>
                      notifier.patch((c) => c.copyWith(hapticsEnabled: v)),
                  title: const Text('Haptic feedback'),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: s.soundEnabled,
                  onChanged: (v) =>
                      notifier.patch((c) => c.copyWith(soundEnabled: v)),
                  title: const Text('Move sounds'),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          const EyebrowLabel('Training & Stockfish'),
          const SizedBox(height: 8),
          DnaSurface(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Default analysis preset',
                  style: context.textStyles.titleSmall,
                ),
                const SizedBox(height: 8),
                SegmentedButton<AnalysisMode>(
                  segments: AnalysisMode.values
                      .map((m) => ButtonSegment(value: m, label: Text(m.label)))
                      .toList(),
                  selected: {s.analysisMode},
                  onSelectionChanged: (v) =>
                      notifier.patch((c) => c.copyWith(analysisMode: v.first)),
                ),
                const SizedBox(height: 14),
                Text(
                  'Daily study target',
                  style: context.textStyles.titleSmall,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [5, 10, 15, 20, 30].map((m) {
                    return ChoiceChip(
                      label: Text('$m min'),
                      selected: s.dailyMinutes == m,
                      onSelected: (_) =>
                          notifier.patch((c) => c.copyWith(dailyMinutes: m)),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: s.reminderEnabled,
                  onChanged: (v) =>
                      notifier.patch((c) => c.copyWith(reminderEnabled: v)),
                  title: const Text('Daily study reminder preference'),
                  subtitle: const Text(
                    'Stored locally; no background push servers',
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          const EyebrowLabel('Data & privacy'),
          const SizedBox(height: 8),
          DnaSurface(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                    Icons.download_for_offline_outlined,
                    color: dna.primary,
                  ),
                  title: const Text('Refresh daily puzzle cache'),
                  subtitle: const Text(
                    'Fetch latest Lichess daily puzzle for offline use',
                  ),
                  onTap: () async {
                    final added = await ref
                        .read(puzzleRepositoryProvider)
                        .downloadAdditionalPack();
                    ref.read(dataVersionProvider.notifier).bump();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          added > 0
                              ? 'Daily puzzle updated and cached offline.'
                              : 'Already up to date (or offline). Starter pack remains ready.',
                        ),
                      ),
                    );
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.share_outlined, color: dna.primary),
                  title: const Text('Export analytics report JSON'),
                  subtitle: const Text(
                    'Share a snapshot of your descriptive stats',
                  ),
                  onTap: () async {
                    final games = await ref
                        .read(gameRepositoryProvider)
                        .getGames(limit: 2000);
                    final summary = AnalyticsEngine.summarize(games);
                    final payload = const JsonEncoder.withIndent('  ').convert({
                      'app': 'Chess DNA',
                      'exportedAt': DateTime.now().toIso8601String(),
                      'games': summary.totalGames,
                      'wins': summary.wins,
                      'draws': summary.draws,
                      'losses': summary.losses,
                      'winRatePct': double.parse(
                        summary.winRate.toStringAsFixed(1),
                      ),
                      'analyzedGames': summary.analyzedCount,
                      'openings': summary.openings
                          .take(20)
                          .map(
                            (o) => {
                              'eco': o.eco,
                              'name': o.label,
                              'games': o.games,
                              'winRatePct': double.parse(
                                o.winRate.toStringAsFixed(1),
                              ),
                            },
                          )
                          .toList(),
                    });
                    await SharePlus.instance.share(
                      ShareParams(
                        text: payload,
                        subject: 'Chess DNA Report JSON',
                      ),
                    );
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.delete_forever_outlined, color: dna.loss),
                  title: Text(
                    'Clear all local user data',
                    style: TextStyle(color: dna.loss),
                  ),
                  subtitle: const Text(
                    'Keeps bundled offline puzzles & lessons',
                  ),
                  onTap: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Delete all local data?'),
                        content: const Text(
                          'This permanently deletes imported games, Stockfish analyses, profiles, lesson progress, and training logs on this device.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            child: const Text('Cancel'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.of(ctx).pop(true),
                            child: const Text('Delete'),
                          ),
                        ],
                      ),
                    );
                    if (ok == true) {
                      await ref.read(appDatabaseProvider).clearAllUserData();
                      ref.read(dataVersionProvider.notifier).bump();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('All local user data cleared.'),
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          const EyebrowLabel('Legal & attribution'),
          const SizedBox(height: 8),
          DnaSurface(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.privacy_tip_outlined, color: dna.primary),
                  title: const Text('Privacy Policy'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/legal/privacy'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.gavel_outlined, color: dna.primary),
                  title: const Text('Open-Source & GPL-3.0 Notices'),
                  subtitle: const Text(
                    'Stockfish, dartchess, chessground, Lichess CC0',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/legal/licenses'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.info_outline_rounded, color: dna.primary),
                  title: const Text('About Chess DNA'),
                  subtitle: const Text('Version 1.0.0 · Local-first, GPL-3.0'),
                  onTap: () => showAboutDialog(
                    context: context,
                    applicationName: 'Chess DNA',
                    applicationVersion: '1.0.0',
                    applicationLegalese:
                        'GPL-3.0-or-later · Know your game. Master your game.',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
