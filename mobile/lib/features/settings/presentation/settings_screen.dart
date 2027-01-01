import 'dart:io';

import 'package:chessground/chessground.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/engine/engine_asset_manager.dart';
import '../../../core/engine/engine_models.dart';
import '../../../core/network/api_client.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/board_themes.dart';
import '../../../core/theme/chess_dna_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../analyze/presentation/bulk_analysis_sheet.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _downloadingNnue = false;
  double _nnueFrac = 0;
  String? _nnueMsg;
  CancelToken? _nnueCancel;

  @override
  void dispose() {
    _nnueCancel?.cancel();
    super.dispose();
  }

  Future<void> _downloadNnue() async {
    final cancel = CancelToken();
    setState(() {
      _downloadingNnue = true;
      _nnueFrac = 0;
      _nnueMsg = 'Starting download…';
      _nnueCancel = cancel;
    });
    try {
      await ref
          .read(engineAssetManagerProvider)
          .downloadAll(
            cancelToken: cancel,
            onProgress: (done, total, msg) {
              if (!mounted) return;
              setState(() {
                _nnueFrac = total > 0 ? done / total : 0;
                _nnueMsg = msg;
              });
            },
          );
      ref.read(dataVersionProvider.notifier).bump();
    } catch (e) {
      if (mounted) setState(() => _nnueMsg = e.toString());
    } finally {
      if (mounted) {
        setState(() {
          _downloadingNnue = false;
          _nnueCancel = null;
        });
      }
    }
  }

  Future<void> _exportBackup() async {
    final json = await ref.read(backupServiceProvider).exportBackupJson();
    await SharePlus.instance.share(
      ShareParams(
        text: json,
        subject: 'Chess DNA Local Backup',
      ),
    );
  }

  Future<void> _restoreBackup() async {
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['json', 'txt'],
      );
      if (picked.isEmpty || picked.first.path == null) return;
      final content = await File(picked.first.path!).readAsString();
      final res = await ref
          .read(backupServiceProvider)
          .restoreBackupJson(content);
      ref.read(dataVersionProvider.notifier).bump();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Restored ${res.games} new ${res.games == 1 ? 'game' : 'games'}, '
            '${res.analyses} analyzed ${res.analyses == 1 ? 'move' : 'moves'}, '
            'and ${res.lessons} ${res.lessons == 1 ? 'lesson' : 'lessons'}.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Restore failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    final s = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final assetStatus = ref.watch(engineAssetStatusProvider).value;
    final games = ref.watch(allGamesProvider).value ?? const [];

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 32),
        children: [
          const EyebrowLabel('Account & progress'),
          const SizedBox(height: 6),
          DnaListGroup(
            children: [
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.people_outline_rounded,
                  color: dna.primary,
                ),
                title: const Text('Connected accounts'),
                subtitle: const Text('Chess.com, Lichess & local imports'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/profile'),
              ),
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.calendar_today_outlined,
                  color: dna.primary,
                ),
                title: const Text('Progress & achievements'),
                subtitle: const Text('Streaks, activity calendar & badges'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/progress'),
              ),
            ],
          ),

          const SizedBox(height: 16),
          const EyebrowLabel('Appearance & board'),
          const SizedBox(height: 8),
          DnaSurface(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('App theme', style: context.textStyles.titleSmall),
                const SizedBox(height: 6),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.system,
                        label: Text('System'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        label: Text('Light'),
                      ),
                      ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                    ],
                    selected: {s.themeMode},
                    onSelectionChanged: (v) =>
                        notifier.patch((c) => c.copyWith(themeMode: v.first)),
                  ),
                ),
                const SizedBox(height: 12),
                Text('Board palette', style: context.textStyles.titleSmall),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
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
                const SizedBox(height: 12),
                Text('Piece set', style: context.textStyles.titleSmall),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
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
                const SizedBox(height: 4),
                SwitchListTile.adaptive(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: s.hapticsEnabled,
                  onChanged: (v) =>
                      notifier.patch((c) => c.copyWith(hapticsEnabled: v)),
                  title: const Text('Haptic feedback'),
                ),
                SwitchListTile.adaptive(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: s.soundEnabled,
                  onChanged: (v) =>
                      notifier.patch((c) => c.copyWith(soundEnabled: v)),
                  title: const Text('Move sounds'),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),
          const EyebrowLabel('Stockfish & training'),
          const SizedBox(height: 8),
          DnaSurface(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Default analysis preset',
                  style: context.textStyles.titleSmall,
                ),
                const SizedBox(height: 6),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<AnalysisMode>(
                    segments: AnalysisMode.values
                        .map((m) => ButtonSegment(value: m, label: Text(m.label)))
                        .toList(),
                    selected: {s.analysisMode},
                    onSelectionChanged: (v) =>
                        notifier.patch((c) => c.copyWith(analysisMode: v.first)),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(Icons.memory_rounded, size: 18, color: dna.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _nnueMsg ??
                            assetStatus?.summaryLabel ??
                            (kExternalNnue
                                ? 'Checking offline engine…'
                                : 'Stockfish 18 bundled offline'),
                        style: context.textStyles.bodySmall,
                      ),
                    ),
                  ],
                ),
                if (kExternalNnue && (assetStatus == null || !assetStatus.isReady)) ...[
                  const SizedBox(height: 8),
                  if (_downloadingNnue) ...[
                    LinearProgressIndicator(value: _nnueFrac),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => _nnueCancel?.cancel(),
                        child: const Text('Cancel'),
                      ),
                    ),
                  ] else
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _downloadNnue,
                        icon: const Icon(
                          Icons.download_for_offline_outlined,
                          size: 17,
                        ),
                        label: const Text('Download engine data (~107 MB)'),
                      ),
                    ),
                ] else if (kExternalNnue && assetStatus?.isReady == true) ...[
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () async {
                        await ref
                            .read(engineAssetManagerProvider)
                            .deleteDownloadedAssets();
                        ref.read(dataVersionProvider.notifier).bump();
                        if (mounted) {
                          setState(
                            () => _nnueMsg = 'Offline engine data removed.',
                          );
                        }
                      },
                      child: Text(
                        'Free 107 MB',
                        style: TextStyle(color: dna.loss),
                      ),
                    ),
                  ),
                ],
                const Divider(height: 16),
                InkWell(
                  onTap: games.isEmpty
                      ? null
                      : () => showBulkAnalysisSheet(context, allGames: games),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text('Analyze multiple games'),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: dna.inkMuted,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),
          const EyebrowLabel('Backup, data & privacy'),
          const SizedBox(height: 6),
          DnaListGroup(
            children: [
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.backup_outlined, color: dna.primary),
                title: const Text('Export backup'),
                subtitle: const Text(
                  'Games, reviews, puzzles, lessons & settings',
                ),
                onTap: _exportBackup,
              ),
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.restore_outlined, color: dna.primary),
                title: const Text('Restore backup'),
                subtitle: const Text('Safely merges without duplicates'),
                onTap: _restoreBackup,
              ),
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.download_for_offline_outlined,
                  color: dna.primary,
                ),
                title: const Text('Refresh daily puzzle'),
                subtitle: const Text(
                  'Fetch today’s Lichess puzzle for offline play',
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
                            ? 'Daily puzzle updated and saved offline.'
                            : 'Already up to date (or offline).',
                      ),
                    ),
                  );
                },
              ),
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.delete_forever_outlined, color: dna.loss),
                title: Text(
                  'Clear all local user data',
                  style: TextStyle(color: dna.loss),
                ),
                subtitle: const Text('Keeps bundled offline puzzles & lessons'),
                onTap: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Delete all local data?'),
                      content: const Text(
                        'Permanently deletes imported games, analyses, profiles, lesson progress, and training logs on this device.',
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

          const SizedBox(height: 16),
          const EyebrowLabel('Legal & attribution'),
          const SizedBox(height: 6),
          DnaListGroup(
            children: [
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.privacy_tip_outlined, color: dna.primary),
                title: const Text('Privacy Policy'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/legal/privacy'),
              ),
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.gavel_outlined, color: dna.primary),
                title: const Text('Open-Source & GPL-3.0 Notices'),
                subtitle: const Text(
                  'Stockfish 18, dartchess, chessground, Lichess CC0',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/legal/licenses'),
              ),
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.info_outline_rounded, color: dna.primary),
                title: const Text('About Chess DNA'),
                subtitle: const Text(
                  'Version 0.2.1 · ${kExternalNnue ? 'Lightweight' : 'Full offline'} · GPL-3.0',
                ),
                onTap: () => showAboutDialog(
                  context: context,
                  applicationName: 'Chess DNA',
                  applicationVersion: '0.2.1',
                  applicationLegalese:
                      'GPL-3.0-or-later · Know your game. Master your game.',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
