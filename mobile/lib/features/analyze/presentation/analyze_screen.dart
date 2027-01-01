import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/chess/chess_utils.dart';
import '../../../core/chess/eval_math.dart';
import '../../../core/engine/engine_models.dart';
import '../../../core/models/domain_models.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/chess_dna_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/main_scaffold.dart';
import '../domain/analytics_engine.dart';
import '../domain/dna_profile_engine.dart';
import 'bulk_analysis_sheet.dart';
import 'charts/dna_radar_chart.dart';
import 'charts/rating_line_chart.dart';

/// Refined V0.2 Analytics hub: Overview, Chess DNA, Openings, and Games with bulk Stockfish queue.
class AnalyzeScreen extends ConsumerStatefulWidget {
  const AnalyzeScreen({super.key, this.initialTab});
  final String? initialTab;

  @override
  ConsumerState<AnalyzeScreen> createState() => _AnalyzeScreenState();
}

class _AnalyzeScreenState extends ConsumerState<AnalyzeScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  String _selectedSpeed = 'all';
  String _rangeFilter = 'all'; // all | 30d | 7d
  String _openingColor = 'all';
  String _gameFilter = 'all'; // all | wins | losses | draws | analyzed | unanalyzed
  String _gameColorFilter = 'all'; // all | white | black
  String _searchQuery = '';
  bool _selectMode = false;
  final Set<String> _selectedIds = <String>{};

  @override
  void initState() {
    super.initState();
    final idx = switch (widget.initialTab) {
      'dna' => 1,
      'openings' => 2,
      'games' => 3,
      _ => 0,
    };
    _tabCtrl = TabController(length: 4, vsync: this, initialIndex: idx);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  List<GameRecord> _applyRangeFilter(List<GameRecord> games) {
    if (_rangeFilter == 'all') return games;
    final days = _rangeFilter == '7d' ? 7 : 30;
    final cutoff = DateTime.now().subtract(Duration(days: days));
    return games.where((g) => !g.playedAt.isBefore(cutoff)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    final gamesAsync = ref.watch(allGamesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Analyze'),
        actions: [
          IconButton(
            tooltip: 'Bulk Stockfish analysis',
            icon: Icon(Icons.memory_rounded, size: 21, color: dna.primary),
            onPressed: () {
              final games = gamesAsync.value ?? const [];
              if (games.isNotEmpty) {
                showBulkAnalysisSheet(context, allGames: games);
              }
            },
          ),
          IconButton(
            tooltip: 'Import games',
            icon: Icon(Icons.add_rounded, size: 24, color: dna.inkSecondary),
            onPressed: () => context.push('/analyze/import'),
          ),
          const TopBarActions(),
        ],
        bottom: TabBar(
          controller: _tabCtrl,
          labelColor: dna.primary,
          unselectedLabelColor: dna.inkMuted,
          indicatorColor: dna.primary,
          indicatorWeight: 2.5,
          labelPadding: const EdgeInsets.symmetric(horizontal: 4),
          labelStyle: context.textStyles.labelLarge?.copyWith(fontSize: 13),
          tabs: const [
            Tab(text: 'Overview'),
            Tab(text: 'DNA'),
            Tab(text: 'Openings'),
            Tab(text: 'Games'),
          ],
        ),
      ),
      body: gamesAsync.when(
        loading: () => const DnaLoadingBlock(label: 'Loading game archive…'),
        error: (e, _) => Padding(
          padding: const EdgeInsets.all(14),
          child: DnaErrorState(
            message: e.toString(),
            onRetry: () => ref.read(dataVersionProvider.notifier).bump(),
          ),
        ),
        data: (games) {
          if (games.isEmpty) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
              children: [
                DnaSurface(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: dna.primarySoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.insights_outlined,
                              size: 20,
                              color: dna.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Import games to build your Chess DNA',
                                  style: context.textStyles.titleMedium,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Private on-device analysis for Chess.com, Lichess, or PGN files.',
                                  style: context.textStyles.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () => context.push('/analyze/import'),
                          icon: const Icon(Icons.download_rounded, size: 18),
                          label: const Text('Import games'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          DnaTag(
                            label: 'Chess.com',
                            color: dna.inkSecondary,
                            backgroundColor: dna.surfaceMuted,
                          ),
                          DnaTag(
                            label: 'Lichess',
                            color: dna.inkSecondary,
                            backgroundColor: dna.surfaceMuted,
                          ),
                          DnaTag(
                            label: 'PGN file',
                            color: dna.inkSecondary,
                            backgroundColor: dna.surfaceMuted,
                          ),
                          DnaTag(
                            label: 'Offline demo',
                            color: dna.inkSecondary,
                            backgroundColor: dna.surfaceMuted,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            );
          }

          final ranged = _applyRangeFilter(games);
          return TabBarView(
            controller: _tabCtrl,
            children: [
              _OverviewTab(
                allGames: games,
                rangedGames: ranged,
                selectedSpeed: _selectedSpeed,
                rangeFilter: _rangeFilter,
                onSpeedChanged: (s) => setState(() => _selectedSpeed = s),
                onRangeChanged: (r) => setState(() => _rangeFilter = r),
              ),
              const _DnaTab(),
              _OpeningsTab(
                games: ranged,
                colorFilter: _openingColor,
                onColorChanged: (c) => setState(() => _openingColor = c),
                onInspectOpening: (family) {
                  setState(() {
                    _searchQuery = family;
                    _gameFilter = 'all';
                  });
                  _tabCtrl.animateTo(3);
                },
              ),
              _GamesTab(
                games: games,
                filter: _gameFilter,
                colorFilter: _gameColorFilter,
                searchQuery: _searchQuery,
                selectMode: _selectMode,
                selectedIds: _selectedIds,
                onFilterChanged: (f) => setState(() => _gameFilter = f),
                onColorChanged: (c) => setState(() => _gameColorFilter = c),
                onSearchChanged: (q) => setState(() => _searchQuery = q),
                onToggleSelectMode: () => setState(() {
                  _selectMode = !_selectMode;
                  if (!_selectMode) _selectedIds.clear();
                }),
                onToggleGame: (id) => setState(() {
                  if (!_selectedIds.add(id)) _selectedIds.remove(id);
                }),
                onAnalyzeSelected: () {
                  final chosen = games
                      .where((g) => _selectedIds.contains(g.id))
                      .toList();
                  showBulkAnalysisSheet(
                    context,
                    allGames: games,
                    preselectedGames: chosen,
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

class _OverviewTab extends ConsumerWidget {
  const _OverviewTab({
    required this.allGames,
    required this.rangedGames,
    required this.selectedSpeed,
    required this.rangeFilter,
    required this.onSpeedChanged,
    required this.onRangeChanged,
  });

  final List<GameRecord> allGames;
  final List<GameRecord> rangedGames;
  final String selectedSpeed;
  final String rangeFilter;
  final ValueChanged<String> onSpeedChanged;
  final ValueChanged<String> onRangeChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dna = context.dna;
    final stats = AnalyticsEngine.summarize(rangedGames);
    final plies = ref.watch(allAnalyzedPliesProvider).value ?? const <AnalyzedPly>[];
    final availableSpeeds = stats.ratingSeriesBySpeed.keys.toList();
    final activeRatingSpeed =
        selectedSpeed != 'all' &&
            stats.ratingSeriesBySpeed.containsKey(selectedSpeed)
        ? selectedSpeed
        : (availableSpeeds.firstOrNull ?? 'rapid');
    final series =
        stats.ratingSeriesBySpeed[activeRatingSpeed] ?? const <RatingPoint>[];

    // Phase accuracy from genuine Stockfish-analyzed plies only
    final gameById = {for (final g in allGames) g.id: g};
    final phaseAcc = <GamePhase, List<double>>{};
    for (final p in plies) {
      final g = gameById[p.gameId];
      if (g == null || p.classification == MoveClassification.book) continue;
      final isMine = g.playerColor == 'white' ? p.isWhiteMove : !p.isWhiteMove;
      if (!isMine) continue;
      phaseAcc
          .putIfAbsent(p.phase, () => [])
          .add(EvalMath.winPctLossToAccuracy(p.winPctLoss ?? 0));
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 28),
      children: [
        // Range filter chips + coverage distinction
        Row(
          children: [
            for (final r in const [
              ('all', 'All time'),
              ('30d', '30d'),
              ('7d', '7d'),
            ])
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(r.$2),
                  selected: rangeFilter == r.$1,
                  onSelected: (_) => onRangeChanged(r.$1),
                ),
              ),
            const Spacer(),
            DnaTag(
              label: '${stats.analyzedCount}/${stats.totalGames} analyzed',
              color: stats.analyzedCount > 0 ? dna.primary : dna.inkMuted,
              backgroundColor: stats.analyzedCount > 0
                  ? dna.primarySoft
                  : dna.surfaceMuted,
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Overall record focal block
        DnaSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: MetricValue(
                      label: 'Imported',
                      value: '${stats.totalGames}',
                      caption: '${stats.analyzedCount} w/ engine',
                      compact: true,
                    ),
                  ),
                  Expanded(
                    child: MetricValue(
                      label: 'Win rate',
                      value: Formatters.pct(stats.winRate),
                      valueColor: dna.win,
                      caption: 'Best: ${stats.bestWinStreak}W',
                      compact: true,
                    ),
                  ),
                  Expanded(
                    child: MetricValue(
                      label: 'Avg Acc.',
                      value: stats.avgAccuracy != null
                          ? Formatters.pct(stats.avgAccuracy!, decimals: 1)
                          : '—',
                      caption: stats.analyzedCount > 0
                          ? 'Engine only'
                          : 'Unanalyzed',
                      compact: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              WdlBar(
                wins: stats.wins,
                draws: stats.draws,
                losses: stats.losses,
                height: 10,
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${stats.wins} wins',
                    style: context.textStyles.bodySmall?.copyWith(
                      color: dna.win,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '${stats.draws} draws',
                    style: context.textStyles.bodySmall,
                  ),
                  Text(
                    '${stats.losses} losses',
                    style: context.textStyles.bodySmall?.copyWith(
                      color: dna.loss,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              if (stats.analyzedCount < stats.totalGames) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        showBulkAnalysisSheet(context, allGames: allGames),
                    icon: const Icon(Icons.memory_rounded, size: 17),
                    label: Text(
                      'Bulk analyze ${stats.totalGames - stats.analyzedCount} unanalyzed game(s)',
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Rating progression
        const SectionHeader(
          title: 'Rating progression',
          subtitle: 'Rated games only · tap chart to inspect',
        ),
        const SizedBox(height: 8),
        DnaSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (availableSpeeds.isNotEmpty) ...[
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: availableSpeeds.map((sp) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(Formatters.capitalize(sp)),
                          selected: sp == activeRatingSpeed,
                          onSelected: (_) => onSpeedChanged(sp),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              if (series.length >= 2)
                Builder(
                  builder: (_) {
                    final delta = series.last.rating - series.first.rating;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Text(
                            '${series.last.rating}',
                            style: context.textStyles.headlineMedium,
                          ),
                          const SizedBox(width: 8),
                          DnaTag(
                            label:
                                '${delta >= 0 ? '+' : ''}$delta (${series.length}g)',
                            color: delta >= 0 ? dna.win : dna.loss,
                            backgroundColor: (delta >= 0 ? dna.win : dna.loss)
                                .withValues(alpha: 0.12),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              RatingLineChart(points: series, height: 165),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Open-canvas momentum strip (replaces twin bordered cards)
        const SectionHeader(title: 'Recent momentum'),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: _MomentumMetric(comp: stats.weeklyComparison)),
            Container(width: 1, height: 42, color: dna.border),
            const SizedBox(width: 14),
            Expanded(child: _MomentumMetric(comp: stats.monthlyComparison)),
          ],
        ),

        const SizedBox(height: 16),

        // Phase performance strictly from Stockfish-analyzed games
        const SectionHeader(
          title: 'Phase accuracy',
          subtitle: 'Requires Stockfish-analyzed games',
        ),
        const SizedBox(height: 8),
        if (stats.analyzedCount < 2 || phaseAcc.isEmpty)
          Text(
            'Only ${stats.analyzedCount} game(s) analyzed with Stockfish. Queue 3+ games to unlock opening, middlegame, and endgame accuracy.',
            style: context.textStyles.bodyMedium,
          )
        else
          DnaListGroup(
            children: GamePhase.values.map((ph) {
              final list = phaseAcc[ph] ?? const [];
              final avg = list.isEmpty ? null : EvalMath.aggregateAccuracy(list);
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 96,
                      child: Text(
                        ph.label,
                        style: context.textStyles.titleMedium,
                      ),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: avg != null ? (avg / 100.0).clamp(0.0, 1.0) : 0,
                          minHeight: 7,
                          backgroundColor: dna.surfaceMuted,
                          valueColor: AlwaysStoppedAnimation(dna.primary),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 68,
                      child: Text(
                        avg != null
                            ? '${avg.toStringAsFixed(1)}% (${list.length})'
                            : '—',
                        textAlign: TextAlign.right,
                        style: context.textStyles.labelMedium?.copyWith(
                          color: dna.inkSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),

        const SizedBox(height: 16),
        const SectionHeader(title: 'By color'),
        const SizedBox(height: 4),
        DnaListGroup(
          children: stats.byColor.map((s) => _SplitRow(split: s)).toList(),
        ),

        const SizedBox(height: 14),
        const SectionHeader(title: 'By time control'),
        const SizedBox(height: 4),
        DnaListGroup(
          children: stats.bySpeed.map((s) => _SplitRow(split: s)).toList(),
        ),

        const SizedBox(height: 14),
        const SectionHeader(title: 'Against opponent strength'),
        const SizedBox(height: 4),
        DnaListGroup(
          children: stats.byOpponentStrength
              .map((s) => _SplitRow(split: s))
              .toList(),
        ),

        const SizedBox(height: 14),
        const SectionHeader(title: 'Game length (moves)'),
        const SizedBox(height: 8),
        Row(
          children: stats.lengthDistribution.map((b) {
            final frac = stats.totalGames == 0 ? 0.0 : b.count / stats.totalGames;
            return Expanded(
              child: Column(
                children: [
                  Text('${b.count}', style: context.textStyles.labelLarge),
                  const SizedBox(height: 4),
                  Container(
                    height: 46,
                    width: 24,
                    alignment: Alignment.bottomCenter,
                    decoration: BoxDecoration(
                      color: dna.surfaceMuted,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: FractionallySizedBox(
                      heightFactor: frac.clamp(0.05, 1.0),
                      child: Container(
                        decoration: BoxDecoration(
                          color: dna.primary,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(b.label, style: context.textStyles.bodySmall),
                ],
              ),
            );
          }).toList(),
        ),

        if (stats.timeManagement != null) ...[
          const SizedBox(height: 16),
          const SectionHeader(
            title: 'Time management',
            subtitle: 'Measured strictly on games with clock data',
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: MetricValue(
                  label: 'Avg remaining',
                  value: Formatters.clockSeconds(
                    stats.timeManagement!.avgRemainingSeconds,
                  ),
                  caption: '${stats.timeManagement!.gamesWithClocks} games',
                  compact: true,
                ),
              ),
              Expanded(
                child: MetricValue(
                  label: 'Low-time losses',
                  value: Formatters.pct(stats.timeManagement!.lowTimeLossRate),
                  valueColor: dna.mistake,
                  caption: '${stats.timeManagement!.lowTimeGames} time-trouble',
                  compact: true,
                ),
              ),
            ],
          ),
        ],

        const SizedBox(height: 14),
        Text(
          'Accuracy uses the open Lichess win-probability curve, not Chess.com CAPS. Samples under 5 games are noisy.',
          style: context.textStyles.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _MomentumMetric extends StatelessWidget {
  const _MomentumMetric({required this.comp});
  final PeriodComparison comp;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    final delta = comp.deltaWinRate;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(comp.label, style: context.textStyles.bodySmall),
        const SizedBox(height: 2),
        Text(
          comp.currentGames == 0 ? '—' : Formatters.pct(comp.currentWinRate),
          style: context.textStyles.headlineSmall,
        ),
        Text(
          delta != null
              ? '${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(0)} pts · ${comp.currentGames}g'
              : '${comp.currentGames} game(s)',
          style: context.textStyles.bodySmall?.copyWith(
            color: delta == null
                ? dna.inkMuted
                : (delta >= 0 ? dna.win : dna.loss),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _SplitRow extends StatelessWidget {
  const _SplitRow({required this.split});
  final SplitStats split;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  split.label,
                  style: context.textStyles.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                '${split.winRate.toStringAsFixed(0)}% · ${split.games}g',
                style: context.textStyles.labelMedium?.copyWith(
                  color: dna.inkSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          WdlBar(
            wins: split.wins,
            draws: split.draws,
            losses: split.losses,
            height: 7,
          ),
        ],
      ),
    );
  }
}

class _DnaTab extends ConsumerWidget {
  const _DnaTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dna = context.dna;
    final profileAsync = ref.watch(dnaProfileProvider);
    final games = ref.watch(allGamesProvider).value ?? const [];

    return profileAsync.when(
      loading: () => const DnaLoadingBlock(label: 'Computing player profile…'),
      error: (e, _) => Padding(
        padding: const EdgeInsets.all(14),
        child: DnaErrorState(message: e.toString()),
      ),
      data: (profile) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
          children: [
            DnaSurface(
              child: Column(
                children: [
                  Row(
                    children: [
                      const EyebrowLabel('Player DNA profile'),
                      const Spacer(),
                      DnaTag(
                        label:
                            '${profile.scoredDimensions.length}/${profile.dimensions.length} scored',
                        color: dna.primary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${profile.analyzedGamesCount} Stockfish-analyzed games · ${profile.puzzleAttemptsCount} puzzle attempts',
                      style: context.textStyles.bodySmall,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (profile.canShowRadar) ...[
                    DnaRadarChart(
                      dimensions: profile.scoredDimensions,
                      size: 230,
                    ),
                  ] else
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Column(
                        children: [
                          Icon(
                            Icons.radar_rounded,
                            size: 38,
                            color: dna.inkMuted,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Radar unlocks once 4+ dimensions have real evidence. Run bulk Quick analysis on 3+ games and solve 10 puzzles — Chess DNA never invents scores from game results alone.',
                            textAlign: TextAlign.center,
                            style: context.textStyles.bodyMedium,
                          ),
                          if (games.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              onPressed: () => showBulkAnalysisSheet(
                                context,
                                allGames: games,
                              ),
                              icon: const Icon(Icons.memory_rounded, size: 18),
                              label: const Text('Queue Stockfish analysis'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    'Measures practical execution & habits — distinct from opening style or raw rating.',
                    style: context.textStyles.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            if (profile.strengths.isNotEmpty ||
                profile.priorities.isNotEmpty) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  if (profile.strengths.isNotEmpty)
                    Expanded(
                      child: DnaSurface(
                        color: dna.win.withValues(alpha: 0.07),
                        borderColor: dna.win.withValues(alpha: 0.25),
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            EyebrowLabel('Top strength', color: dna.win),
                            const SizedBox(height: 2),
                            Text(
                              profile.strengths.first.label,
                              style: context.textStyles.titleMedium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${profile.strengths.first.score!.toStringAsFixed(0)} / 100',
                              style: context.textStyles.labelLarge?.copyWith(
                                color: dna.win,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (profile.strengths.isNotEmpty &&
                      profile.priorities.isNotEmpty)
                    const SizedBox(width: 8),
                  if (profile.priorities.isNotEmpty)
                    Expanded(
                      child: DnaSurface(
                        color: dna.mistake.withValues(alpha: 0.07),
                        borderColor: dna.mistake.withValues(alpha: 0.25),
                        padding: const EdgeInsets.all(12),
                        onTap: () =>
                            context.push(profile.priorities.first.actionRoute),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            EyebrowLabel('Top priority', color: dna.mistake),
                            const SizedBox(height: 2),
                            Text(
                              profile.priorities.first.label,
                              style: context.textStyles.titleMedium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${profile.priorities.first.score!.toStringAsFixed(0)} / 100 · ${profile.priorities.first.actionLabel} →',
                              style: context.textStyles.labelMedium?.copyWith(
                                color: dna.mistake,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            const SectionHeader(
              title: 'All 8 dimensions',
              subtitle: 'Open-evidence breakdown with direct drills',
            ),
            const SizedBox(height: 6),
            DnaListGroup(
              children: profile.dimensions
                  .map((d) => _DimensionRow(dim: d))
                  .toList(),
            ),
          ],
        );
      },
    );
  }
}

class _DimensionRow extends StatelessWidget {
  const _DimensionRow({required this.dim});
  final DnaDimension dim;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    final hasScore = dim.hasEvidence;
    final col = !hasScore
        ? dna.inkMuted
        : (dim.score! >= 72
              ? dna.win
              : (dim.score! >= 55 ? dna.accent : dna.mistake));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(dim.label, style: context.textStyles.titleMedium),
              ),
              DnaTag(
                label: dim.confidence.label,
                color: hasScore ? dna.primary : dna.inkMuted,
                backgroundColor: hasScore
                    ? dna.primarySoft
                    : dna.surfaceMuted,
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 30,
                child: Text(
                  hasScore ? dim.score!.toStringAsFixed(0) : '—',
                  textAlign: TextAlign.right,
                  style: context.textStyles.titleLarge?.copyWith(color: col),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: hasScore ? (dim.score! / 100.0).clamp(0.0, 1.0) : 0.0,
              minHeight: 5,
              backgroundColor: dna.surfaceMuted,
              valueColor: AlwaysStoppedAnimation(col),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            '${dim.plainMeaning} (${dim.coverageText})',
            style: context.textStyles.bodySmall,
          ),
          if (hasScore && dim.score! < 70) ...[
            const SizedBox(height: 4),
            InkWell(
              onTap: () => context.push(dim.actionRoute),
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text(
                  '${dim.actionLabel} →',
                  style: context.textStyles.labelMedium?.copyWith(
                    color: dna.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OpeningsTab extends StatelessWidget {
  const _OpeningsTab({
    required this.games,
    required this.colorFilter,
    required this.onColorChanged,
    required this.onInspectOpening,
  });

  final List<GameRecord> games;
  final String colorFilter;
  final ValueChanged<String> onColorChanged;
  final ValueChanged<String> onInspectOpening;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    final stats = AnalyticsEngine.summarize(games);
    final list = colorFilter == 'white'
        ? stats.whiteOpenings
        : (colorFilter == 'black' ? stats.blackOpenings : stats.openings);
    final reliableFocus =
        stats.focusOpening != null && !stats.focusOpening!.isLowSample
        ? stats.focusOpening
        : null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
      children: [
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'all', label: Text('All')),
            ButtonSegment(value: 'white', label: Text('As White')),
            ButtonSegment(value: 'black', label: Text('As Black')),
          ],
          selected: {colorFilter},
          onSelectionChanged: (s) => onColorChanged(s.first),
        ),
        const SizedBox(height: 10),
        if (reliableFocus != null && colorFilter == 'all') ...[
          DnaSurface(
            color: dna.accentSoft,
            borderColor: dna.accent.withValues(alpha: 0.35),
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.lightbulb_outline_rounded,
                  color: dna.accent,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Worth inspecting: ${reliableFocus.label} (${reliableFocus.winRate.toStringAsFixed(0)}% in ${reliableFocus.games}g)',
                        style: context.textStyles.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Win rate alone does not prove an opening is bad. Review early mistakes and stick to center control, rapid development, and early castling.',
                        style: context.textStyles.bodySmall,
                      ),
                      const SizedBox(height: 4),
                      InkWell(
                        onTap: () =>
                            context.push('/learn/lesson/o1_center_development'),
                        child: Text(
                          'Review Opening Principles lesson →',
                          style: context.textStyles.labelMedium?.copyWith(
                            color: dna.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        DnaListGroup(
          children: list.take(25).map((op) {
            return InkWell(
              onTap: () => onInspectOpening(op.label),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (op.eco != null && op.eco!.isNotEmpty) ...[
                          DnaTag(label: op.eco!, color: dna.primary),
                          const SizedBox(width: 6),
                        ],
                        Expanded(
                          child: Text(
                            op.label,
                            style: context.textStyles.titleMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (op.isLowSample)
                          DnaTag(
                            label: 'Low n',
                            color: dna.inkMuted,
                            backgroundColor: dna.surfaceMuted,
                          )
                        else if (op.avgAccuracy != null)
                          Text(
                            'Acc ${op.avgAccuracy!.toStringAsFixed(0)}%',
                            style: context.textStyles.labelMedium?.copyWith(
                              color: dna.primary,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    WdlBar(
                      wins: op.wins,
                      draws: op.draws,
                      losses: op.losses,
                      height: 6,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${op.games}g · ${op.wins}W ${op.draws}D ${op.losses}L · ${op.winRate.toStringAsFixed(0)}% wins',
                      style: context.textStyles.bodySmall,
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _GamesTab extends StatelessWidget {
  const _GamesTab({
    required this.games,
    required this.filter,
    required this.colorFilter,
    required this.searchQuery,
    required this.selectMode,
    required this.selectedIds,
    required this.onFilterChanged,
    required this.onColorChanged,
    required this.onSearchChanged,
    required this.onToggleSelectMode,
    required this.onToggleGame,
    required this.onAnalyzeSelected,
  });

  final List<GameRecord> games;
  final String filter;
  final String colorFilter;
  final String searchQuery;
  final bool selectMode;
  final Set<String> selectedIds;
  final ValueChanged<String> onFilterChanged;
  final ValueChanged<String> onColorChanged;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onToggleSelectMode;
  final ValueChanged<String> onToggleGame;
  final VoidCallback onAnalyzeSelected;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    final q = searchQuery.trim().toLowerCase();
    final filtered = games.where((g) {
      if (filter == 'analyzed' && !g.isAnalyzed) return false;
      if (filter == 'unanalyzed' && g.isAnalyzed) return false;
      if (filter == 'wins' && g.result != 'win') return false;
      if (filter == 'losses' && g.result != 'loss') return false;
      if (filter == 'draws' && g.result != 'draw') return false;
      if (colorFilter != 'all' && g.playerColor != colorFilter) return false;
      if (q.isNotEmpty) {
        final hay =
            '${g.opponentName} ${g.openingName} ${g.openingFamily} ${g.eco ?? ''} ${g.speed}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      onChanged: onSearchChanged,
                      decoration: const InputDecoration(
                        hintText: 'Search opponent, opening, ECO…',
                        prefixIcon: Icon(Icons.search_rounded, size: 19),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    tooltip: selectMode ? 'Cancel selection' : 'Select games',
                    onPressed: onToggleSelectMode,
                    icon: Icon(
                      selectMode
                          ? Icons.close_rounded
                          : Icons.checklist_rounded,
                      size: 20,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final f in const [
                      ('all', 'All'),
                      ('unanalyzed', 'Unanalyzed'),
                      ('analyzed', 'Analyzed'),
                      ('losses', 'Losses'),
                      ('wins', 'Wins'),
                      ('draws', 'Draws'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(f.$2),
                          selected: filter == f.$1,
                          onSelected: (_) => onFilterChanged(f.$1),
                        ),
                      ),
                    for (final c in const [
                      ('white', 'White'),
                      ('black', 'Black'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(c.$2),
                          selected: colorFilter == c.$1,
                          onSelected: (sel) =>
                              onColorChanged(sel ? c.$1 : 'all'),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (selectMode)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            color: dna.primarySoft,
            child: Row(
              children: [
                Text(
                  '${selectedIds.length} selected',
                  style: context.textStyles.labelLarge?.copyWith(
                    color: dna.primary,
                  ),
                ),
                const Spacer(),
                FilledButton.icon(
                  onPressed: selectedIds.isEmpty ? null : onAnalyzeSelected,
                  icon: const Icon(Icons.memory_rounded, size: 17),
                  label: const Text('Analyze selected'),
                ),
              ],
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 4),
            child: Row(
              children: [
                Text(
                  '${filtered.length} game(s)',
                  style: context.textStyles.bodySmall,
                ),
                const Spacer(),
                InkWell(
                  onTap: () => showBulkAnalysisSheet(context, allGames: games),
                  child: Text(
                    'Bulk analyze queue →',
                    style: context.textStyles.labelMedium?.copyWith(
                      color: dna.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: filtered.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: DnaEmptyState(
                      icon: Icons.filter_list_off_rounded,
                      title: 'No matching games',
                      message: 'Adjust search or filter chips above.',
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(14, 2, 14, 24),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) =>
                      Divider(height: 1, color: dna.border.withValues(alpha: 0.7)),
                  itemBuilder: (context, idx) {
                    final g = filtered[idx];
                    final resCol = g.result == 'win'
                        ? dna.win
                        : (g.result == 'draw' ? dna.draw : dna.loss);
                    final isSelected = selectedIds.contains(g.id);

                    return InkWell(
                      onTap: () => selectMode
                          ? onToggleGame(g.id)
                          : context.push('/review/${g.id}'),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          children: [
                            if (selectMode) ...[
                              Icon(
                                isSelected
                                    ? Icons.check_box_rounded
                                    : Icons.check_box_outline_blank_rounded,
                                color: isSelected ? dna.primary : dna.inkMuted,
                                size: 22,
                              ),
                              const SizedBox(width: 8),
                            ],
                            Container(
                              width: 28,
                              height: 28,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: resCol.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: Text(
                                g.result[0].toUpperCase(),
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                  color: resCol,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: g.playerColor == 'white'
                                              ? const Color(0xFFF6F3EC)
                                              : const Color(0xFF1F2421),
                                          border: Border.all(
                                            color: dna.inkMuted,
                                            width: 0.9,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 5),
                                      Expanded(
                                        child: Text(
                                          'vs ${g.opponentName}${g.opponentRating != null ? ' (${g.opponentRating})' : ''}',
                                          style: context.textStyles.titleMedium,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    '${g.openingFamily} · ${Formatters.capitalize(g.speed)} · ${g.moveCount}m · ${Formatters.shortDate(g.playedAt)}',
                                    style: context.textStyles.bodySmall,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (g.isAnalyzed)
                              DnaTag(
                                label:
                                    '${g.playerAccuracy?.toStringAsFixed(0) ?? '—'}%',
                                color: dna.primary,
                              )
                            else
                              Text(
                                'Analyze',
                                style: context.textStyles.labelMedium?.copyWith(
                                  color: dna.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
