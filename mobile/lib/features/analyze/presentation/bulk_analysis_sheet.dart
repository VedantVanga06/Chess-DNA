import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/device/device_battery.dart';
import '../../../core/engine/engine_asset_manager.dart';
import '../../../core/engine/engine_models.dart';
import '../../../core/models/domain_models.dart';
import '../../../core/network/api_client.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/chess_dna_theme.dart';
import '../../../core/widgets/common_widgets.dart';

/// Opens the foreground bulk Stockfish analysis queue modal sheet.
Future<void> showBulkAnalysisSheet(
  BuildContext context, {
  required List<GameRecord> allGames,
  List<GameRecord>? preselectedGames,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _BulkAnalysisSheet(
      allGames: allGames,
      preselectedGames: preselectedGames,
    ),
  );
}

class _BulkAnalysisSheet extends ConsumerStatefulWidget {
  const _BulkAnalysisSheet({required this.allGames, this.preselectedGames});

  final List<GameRecord> allGames;
  final List<GameRecord>? preselectedGames;

  @override
  ConsumerState<_BulkAnalysisSheet> createState() => _BulkAnalysisSheetState();
}

class _BulkAnalysisSheetState extends ConsumerState<_BulkAnalysisSheet> {
  String _scope = 'latest10'; // latest5 | latest10 | latest25 | losses | custom
  AnalysisMode _mode = AnalysisMode.quick;
  bool _prioritizeLosses = true;
  bool _skipAnalyzed = true;
  bool? _isCharging;
  bool _downloadingWeights = false;
  double _downloadFrac = 0;
  String? _downloadStatus;
  CancelToken? _downloadCancel;

  @override
  void initState() {
    super.initState();
    _mode = ref.read(settingsProvider).analysisMode;
    if (widget.preselectedGames != null &&
        widget.preselectedGames!.isNotEmpty) {
      _scope = 'custom';
    }
    _checkBattery();
  }

  @override
  void dispose() {
    _downloadCancel?.cancel();
    super.dispose();
  }

  Future<void> _checkBattery() async {
    final charging = await DeviceBattery.isCharging();
    if (mounted) setState(() => _isCharging = charging);
  }

  List<GameRecord> _targetGames() {
    if (_scope == 'custom' && widget.preselectedGames != null) {
      return widget.preselectedGames!;
    }
    final sorted = List<GameRecord>.from(widget.allGames)
      ..sort((a, b) => b.playedAt.compareTo(a.playedAt));
    final pool = _skipAnalyzed
        ? sorted.where((g) => !g.isAnalyzed).toList()
        : sorted;
    return switch (_scope) {
      'latest5' => pool.take(5).toList(),
      'latest10' => pool.take(10).toList(),
      'latest25' => pool.take(25).toList(),
      'losses' => pool.where((g) => g.result == 'loss').take(10).toList(),
      _ => pool.take(10).toList(),
    };
  }

  Future<void> _downloadWeights() async {
    final cancel = CancelToken();
    setState(() {
      _downloadingWeights = true;
      _downloadFrac = 0;
      _downloadStatus = 'Preparing download…';
      _downloadCancel = cancel;
    });
    try {
      await ref
          .read(engineAssetManagerProvider)
          .downloadAll(
            cancelToken: cancel,
            onProgress: (done, total, msg) {
              if (!mounted) return;
              setState(() {
                _downloadFrac = total > 0 ? done / total : 0;
                _downloadStatus = msg;
              });
            },
          );
      ref.read(dataVersionProvider.notifier).bump();
    } catch (e) {
      if (mounted) {
        setState(() => _downloadStatus = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() {
          _downloadingWeights = false;
          _downloadCancel = null;
        });
      }
    }
  }

  String _formatEta(int? seconds) {
    if (seconds == null || seconds <= 0) return 'Measuring speed…';
    if (seconds < 60) return '~${seconds}s left';
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '~${m}m ${s.toString().padLeft(2, '0')}s left';
  }

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    final qState = ref.watch(bulkAnalysisProvider);
    final qNotifier = ref.read(bulkAnalysisProvider.notifier);
    final assetStatus = ref.watch(engineAssetStatusProvider).value;
    final needsWeights =
        kExternalNnue && (assetStatus == null || !assetStatus.isReady);
    final targets = _targetGames();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        14,
        16,
        18 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: dna.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.memory_rounded, color: dna.primary, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Bulk Stockfish analysis',
                    style: context.textStyles.headlineSmall,
                  ),
                ),
                if (qState.hasWork)
                  DnaTag(
                    label: qState.isRunning
                        ? 'Running'
                        : (qState.waitingForCharger ? 'Waiting charger' : 'Paused'),
                    color: qState.isRunning ? dna.win : dna.accent,
                    backgroundColor: (qState.isRunning ? dna.win : dna.accent)
                        .withValues(alpha: 0.14),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Runs privately on your phone. Checkpoints every game so pausing or switching apps never loses progress.',
              style: context.textStyles.bodySmall,
            ),
            const SizedBox(height: 12),

            // External NNUE download prompt for lightweight APK variant
            if (needsWeights) ...[
              DnaSurface(
                color: dna.accentSoft,
                borderColor: dna.accent.withValues(alpha: 0.4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Offline engine data needed (~107 MB)',
                      style: context.textStyles.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _downloadStatus ??
                          'Download Stockfish’s neural network once to analyze games privately offline.',
                      style: context.textStyles.bodySmall,
                    ),
                    const SizedBox(height: 10),
                    if (_downloadingWeights) ...[
                      LinearProgressIndicator(value: _downloadFrac),
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => _downloadCancel?.cancel(),
                          child: const Text('Cancel download'),
                        ),
                      ),
                    ] else
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _downloadWeights,
                          icon: const Icon(
                            Icons.download_for_offline_rounded,
                            size: 18,
                          ),
                          label: const Text('Download engine data'),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],

            // Active queue progress block
            if (qState.hasWork || qState.totalQueuedGames > 0) ...[
              DnaSurface(
                color: dna.surfaceMuted,
                bordered: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            qState.lastMessage ?? 'Analysis queue active',
                            style: context.textStyles.titleMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          '${qState.completedGames}/${qState.totalQueuedGames}',
                          style: context.textStyles.labelLarge?.copyWith(
                            color: dna.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: qState.overallProgress,
                        minHeight: 6,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Text(
                          qState.isRunning
                              ? 'Move ${qState.currentPly}/${qState.currentTotalPlies}'
                              : '${qState.pendingGames} pending${qState.failedGames > 0 ? ' · ${qState.failedGames} failed' : ''}',
                          style: context.textStyles.bodySmall,
                        ),
                        const Spacer(),
                        if (qState.isRunning)
                          Text(
                            _formatEta(qState.estimatedRemainingSeconds),
                            style: context.textStyles.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                    if (qState.lastError != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        qState.lastError!,
                        style: context.textStyles.bodySmall?.copyWith(
                          color: dna.loss,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        if (qState.isRunning)
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: qNotifier.pause,
                              icon: const Icon(Icons.pause_rounded, size: 18),
                              label: const Text('Pause'),
                            ),
                          )
                        else if (qState.pendingGames > 0)
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: needsWeights
                                  ? null
                                  : () => qNotifier.resume(),
                              icon: const Icon(
                                Icons.play_arrow_rounded,
                                size: 18,
                              ),
                              label: const Text('Resume queue'),
                            ),
                          ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: qNotifier.cancelAndClear,
                          child: Text(
                            'Clear',
                            style: TextStyle(color: dna.loss),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            // Scope selection
            Text('Games to queue', style: context.textStyles.titleSmall),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (widget.preselectedGames != null &&
                    widget.preselectedGames!.isNotEmpty)
                  ChoiceChip(
                    label: Text('Selected (${widget.preselectedGames!.length})'),
                    selected: _scope == 'custom',
                    onSelected: (_) => setState(() => _scope = 'custom'),
                  ),
                for (final item in const [
                  ('latest5', 'Latest 5'),
                  ('latest10', 'Latest 10'),
                  ('latest25', 'Latest 25'),
                  ('losses', 'Recent losses'),
                ])
                  ChoiceChip(
                    label: Text(item.$2),
                    selected: _scope == item.$1,
                    onSelected: (_) => setState(() => _scope = item.$1),
                  ),
              ],
            ),
            const SizedBox(height: 12),

            // Depth preset
            Text('Depth & speed preset', style: context.textStyles.titleSmall),
            const SizedBox(height: 6),
            SegmentedButton<AnalysisMode>(
              segments: AnalysisMode.values
                  .map(
                    (m) => ButtonSegment(
                      value: m,
                      label: Text('${m.label} (d${m.depth})'),
                    ),
                  )
                  .toList(),
              selected: {_mode},
              onSelectionChanged: (v) => setState(() => _mode = v.first),
            ),
            const SizedBox(height: 4),
            Text(_mode.description, style: context.textStyles.bodySmall),
            const SizedBox(height: 10),

            // Options
            SwitchListTile.adaptive(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: _prioritizeLosses,
              onChanged: (v) => setState(() => _prioritizeLosses = v),
              title: const Text('Prioritize losses first'),
            ),
            SwitchListTile.adaptive(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: _skipAnalyzed,
              onChanged: (v) => setState(() => _skipAnalyzed = v),
              title: const Text('Skip already-analyzed games'),
            ),
            SwitchListTile.adaptive(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: qState.batterySaver,
              onChanged: qNotifier.setBatterySaver,
              title: const Text('Battery-saver tuning'),
              subtitle: const Text('Uses less battery with brief cool-downs between games'),
            ),
            SwitchListTile.adaptive(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: qState.chargingOnly,
              onChanged: (v) {
                qNotifier.setChargingOnly(v);
                _checkBattery();
              },
              title: const Text('Analyze only while charging'),
              subtitle: Text(
                _isCharging == null
                    ? 'Checks Android battery status before each game'
                    : (_isCharging! ? 'Device is charging' : 'On battery power'),
              ),
            ),
            const SizedBox(height: 10),

            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: needsWeights || targets.isEmpty
                    ? null
                    : () async {
                        await ref
                            .read(settingsProvider.notifier)
                            .patch((s) => s.copyWith(analysisMode: _mode));
                        final added = await qNotifier.enqueueAndStart(
                          targets,
                          mode: _mode,
                          forceReanalyze: !_skipAnalyzed,
                          prioritizeLosses: _prioritizeLosses,
                        );
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              added > 0
                                  ? 'Queued $added ${added == 1 ? 'game' : 'games'} for ${_mode.label} analysis.'
                                  : 'Selected games are already analyzed.',
                            ),
                          ),
                        );
                      },
                icon: const Icon(Icons.playlist_play_rounded, size: 20),
                label: Text(
                  targets.isEmpty
                      ? 'No unanalyzed games match'
                      : 'Queue ${targets.length} game${targets.length == 1 ? '' : 's'}',
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Note: Analysis runs while Chess DNA stays in the foreground and automatically pauses when backgrounded to respect Android battery limits.',
              style: context.textStyles.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
