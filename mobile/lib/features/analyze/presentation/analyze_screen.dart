import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/domain_models.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/chess_dna_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/main_scaffold.dart';
import '../domain/analytics_engine.dart';
import '../domain/dna_profile_engine.dart';
import 'charts/dna_radar_chart.dart';
import 'charts/rating_line_chart.dart';

/// Core Analytics USP hub: Overview, Chess DNA Profile, Opening Intelligence, and Games.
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
  String _openingColor = 'all';
  String _gameFilter = 'all';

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

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    final gamesAsync = ref.watch(allGamesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Analyze'),
        actions: [
          IconButton(
            tooltip: 'Import games',
            icon: Icon(Icons.add_circle_outline_rounded, color: dna.primary),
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
          labelStyle: context.textStyles.labelLarge?.copyWith(fontSize: 13.5),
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
          padding: const EdgeInsets.all(16),
          child: DnaErrorState(
            message: e.toString(),
            onRetry: () => ref.read(dataVersionProvider.notifier).bump(),
          ),
        ),
        data: (games) {
          if (games.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: DnaEmptyState(
                  icon: Icons.insights_outlined,
                  title: 'Build your Chess DNA',
                  message: 'Import public games from Chess.com or Lichess, or load a PGN file. All processing stays local on your phone.',
                  actionLabel: 'Import games',
                  onAction: () => context.push('/analyze/import'),
                ),
              ),
            );
          }

          return TabBarView(
            controller: _tabCtrl,
            children: [
              _OverviewTab(
                games: games,
                selectedSpeed: _selectedSpeed,
                onSpeedChanged: (s) => setState(() => _selectedSpeed = s),
              ),
              const _DnaTab(),
              _OpeningsTab(
                games: games,
                colorFilter: _openingColor,
                onColorChanged: (c) => setState(() => _openingColor = c),
              ),
              _GamesTab(
                games: games,
                filter: _gameFilter,
                onFilterChanged: (f) => setState(() => _gameFilter = f),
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
    required this.games,
    required this.selectedSpeed,
    required this.onSpeedChanged,
  });

  final List<GameRecord> games;
  final String selectedSpeed;
  final ValueChanged<String> onSpeedChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dna = context.dna;
    final stats = AnalyticsEngine.summarize(games);
    final availableSpeeds = stats.ratingSeriesBySpeed.keys.toList();
    final activeRatingSpeed =
        selectedSpeed != 'all' &&
            stats.ratingSeriesBySpeed.containsKey(selectedSpeed)
        ? selectedSpeed
        : (availableSpeeds.firstOrNull ?? 'rapid');
    final series =
        stats.ratingSeriesBySpeed[activeRatingSpeed] ?? const <RatingPoint>[];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
      children: [
        // Top summary card
        DnaSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const EyebrowLabel('Overall record'),
                  const Spacer(),
                  DnaTag(
                    label:
                        '${stats.analyzedCount}/${stats.totalGames} analyzed',
                    color: dna.primary,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: MetricValue(
                      label: 'Games',
                      value: '${stats.totalGames}',
                    ),
                  ),
                  Expanded(
                    child: MetricValue(
                      label: 'Win rate',
                      value: Formatters.pct(stats.winRate),
                      valueColor: dna.win,
                    ),
                  ),
                  Expanded(
                    child: MetricValue(
                      label: 'Best streak',
                      value: '${stats.bestWinStreak}W',
                      caption: 'Loss: ${stats.bestLossStreak}L',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              WdlBar(
                wins: stats.wins,
                draws: stats.draws,
                losses: stats.losses,
                height: 10,
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${stats.wins} wins',
                    style: context.textStyles.bodySmall?.copyWith(
                      color: dna.win,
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
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // Rating history
        const SectionHeader(
          title: 'Rating progression',
          subtitle: 'Rated standard games imported locally',
        ),
        const SizedBox(height: 10),
        DnaSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (availableSpeeds.isNotEmpty) ...[
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: availableSpeeds.map((sp) {
                      final active = sp == activeRatingSpeed;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(Formatters.capitalize(sp)),
                          selected: active,
                          onSelected: (_) => onSpeedChanged(sp),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (series.length >= 2) ...[
                Builder(
                  builder: (_) {
                    final delta = series.last.rating - series.first.rating;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          Text(
                            '${series.last.rating}',
                            style: context.textStyles.headlineSmall?.copyWith(
                              fontFamily: ChessDnaTheme.bodyFont,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 8),
                          DnaTag(
                            label:
                                '${delta >= 0 ? '+' : ''}$delta over ${series.length} games',
                            color: delta >= 0 ? dna.win : dna.loss,
                            backgroundColor: (delta >= 0 ? dna.win : dna.loss)
                                .withValues(alpha: 0.12),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
              RatingLineChart(points: series),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // Period comparison
        const SectionHeader(title: 'Recent momentum'),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: _ComparisonCard(comp: stats.weeklyComparison)),
            const SizedBox(width: 10),
            Expanded(child: _ComparisonCard(comp: stats.monthlyComparison)),
          ],
        ),

        const SizedBox(height: 18),

        // Color & Time controls
        const SectionHeader(title: 'By color'),
        const SizedBox(height: 10),
        DnaSurface(
          child: Column(
            children: stats.byColor.map((s) => _SplitRow(split: s)).toList(),
          ),
        ),

        const SizedBox(height: 18),
        const SectionHeader(title: 'By time control'),
        const SizedBox(height: 10),
        DnaSurface(
          child: Column(
            children: stats.bySpeed.map((s) => _SplitRow(split: s)).toList(),
          ),
        ),

        const SizedBox(height: 18),
        const SectionHeader(title: 'Against opponent strength'),
        const SizedBox(height: 10),
        DnaSurface(
          child: Column(
            children: stats.byOpponentStrength
                .map((s) => _SplitRow(split: s))
                .toList(),
          ),
        ),

        const SizedBox(height: 18),
        const SectionHeader(title: 'Game length distribution'),
        const SizedBox(height: 10),
        DnaSurface(
          child: Row(
            children: stats.lengthDistribution.map((b) {
              final frac = stats.totalGames == 0
                  ? 0.0
                  : b.count / stats.totalGames;
              return Expanded(
                child: Column(
                  children: [
                    Text('${b.count}', style: context.textStyles.labelLarge),
                    const SizedBox(height: 6),
                    Container(
                      height: 54,
                      width: 24,
                      alignment: Alignment.bottomCenter,
                      decoration: BoxDecoration(
                        color: dna.surfaceMuted,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: FractionallySizedBox(
                        heightFactor: frac.clamp(0.05, 1.0),
                        child: Container(
                          decoration: BoxDecoration(
                            color: dna.primary,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text('${b.label}m', style: context.textStyles.bodySmall),
                  ],
                ),
              );
            }).toList(),
          ),
        ),

        if (stats.timeManagement != null) ...[
          const SizedBox(height: 18),
          const SectionHeader(
            title: 'Clock & time management',
            subtitle: 'Measured strictly on games containing clock data',
          ),
          const SizedBox(height: 10),
          DnaSurface(
            child: Row(
              children: [
                Expanded(
                  child: MetricValue(
                    label: 'Avg left',
                    value: Formatters.clockSeconds(
                      stats.timeManagement!.avgRemainingSeconds,
                    ),
                    caption: '${stats.timeManagement!.gamesWithClocks} games',
                  ),
                ),
                Expanded(
                  child: MetricValue(
                    label: 'Low-time losses',
                    value: Formatters.pct(
                      stats.timeManagement!.lowTimeLossRate,
                    ),
                    valueColor: dna.mistake,
                    caption:
                        '${stats.timeManagement!.lowTimeGames} time-trouble',
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 16),
        Text(
          'Methodology note: Accuracy uses the open Lichess win-probability curve, not Chess.com’s proprietary CAPS metric. Sample sizes under 5 games are noisy.',
          style: context.textStyles.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _ComparisonCard extends StatelessWidget {
  const _ComparisonCard({required this.comp});
  final PeriodComparison comp;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    final delta = comp.deltaWinRate;
    return DnaSurface(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(comp.label, style: context.textStyles.bodySmall),
          const SizedBox(height: 6),
          Text(
            comp.currentGames == 0 ? '—' : Formatters.pct(comp.currentWinRate),
            style: context.textStyles.headlineSmall?.copyWith(
              fontFamily: ChessDnaTheme.bodyFont,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            delta != null
                ? '${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(0)} pts · ${comp.currentGames}g'
                : '${comp.currentGames} recent game(s)',
            style: context.textStyles.bodySmall?.copyWith(
              color: delta == null
                  ? dna.inkMuted
                  : (delta >= 0 ? dna.win : dna.loss),
            ),
          ),
        ],
      ),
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
      padding: const EdgeInsets.symmetric(vertical: 7),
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
        padding: const EdgeInsets.all(16),
        child: DnaErrorState(message: e.toString()),
      ),
      data: (profile) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
          children: [
            DnaSurface(
              child: Column(
                children: [
                  const EyebrowLabel('Explainable player DNA'),
                  const SizedBox(height: 6),
                  Text(
                    '${profile.scoredDimensions.length} of ${profile.dimensions.length} dimensions scored',
                    style: context.textStyles.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${profile.analyzedGamesCount} Stockfish-analyzed games · ${profile.puzzleAttemptsCount} puzzle attempts',
                    style: context.textStyles.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  if (profile.canShowRadar) ...[
                    DnaRadarChart(dimensions: profile.scoredDimensions),
                    if (profile.scoredDimensions.length <
                        profile.dimensions.length) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Showing ${profile.scoredDimensions.length} scored axes. Unscored axes await more evidence.',
                        style: context.textStyles.bodySmall,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ] else
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 14,
                        horizontal: 8,
                      ),
                      child: Column(
                        children: [
                          Icon(
                            Icons.radar_rounded,
                            size: 42,
                            color: dna.inkMuted,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Radar chart unlocks once at least 4 dimensions have real evidence. Run Stockfish review on 3+ games and solve 10 puzzles — Chess DNA never invents scores.',
                            textAlign: TextAlign.center,
                            style: context.textStyles.bodyMedium,
                          ),
                          if (games.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            FilledButton.icon(
                              onPressed: () => context.push(
                                '/review/${games.first.id}?run=1',
                              ),
                              icon: const Icon(Icons.memory_rounded, size: 18),
                              label: const Text('Analyze latest game'),
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
            if (profile.strengths.isNotEmpty ||
                profile.priorities.isNotEmpty) ...[
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (profile.strengths.isNotEmpty)
                    Expanded(
                      child: DnaSurface(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            EyebrowLabel('Strength', color: dna.win),
                            const SizedBox(height: 4),
                            Text(
                              profile.strengths.first.label,
                              style: context.textStyles.titleMedium,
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
                    const SizedBox(width: 10),
                  if (profile.priorities.isNotEmpty)
                    Expanded(
                      child: DnaSurface(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            EyebrowLabel('Priority', color: dna.mistake),
                            const SizedBox(height: 4),
                            Text(
                              profile.priorities.first.label,
                              style: context.textStyles.titleMedium,
                            ),
                            Text(
                              '${profile.priorities.first.score!.toStringAsFixed(0)} / 100',
                              style: context.textStyles.labelLarge?.copyWith(
                                color: dna.mistake,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 18),
            const SectionHeader(
              title: 'All dimensions',
              subtitle: 'Tap info on any row to see evidence & formula',
            ),
            const SizedBox(height: 10),
            ...profile.dimensions.map((d) => _DimensionTile(dim: d)),
          ],
        );
      },
    );
  }
}

class _DimensionTile extends StatelessWidget {
  const _DimensionTile({required this.dim});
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
      padding: const EdgeInsets.only(bottom: 10),
      child: DnaSurface(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(dim.label, style: context.textStyles.titleMedium),
                ),
                Text(
                  hasScore ? dim.score!.toStringAsFixed(0) : '—',
                  style: context.textStyles.titleLarge?.copyWith(
                    fontFamily: ChessDnaTheme.bodyFont,
                    color: col,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: hasScore ? (dim.score! / 100.0).clamp(0.0, 1.0) : 0.0,
                minHeight: 6,
                backgroundColor: dna.surfaceMuted,
                valueColor: AlwaysStoppedAnimation(col),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                DnaTag(
                  label: dim.confidence.label,
                  color: hasScore ? dna.primary : dna.inkMuted,
                  backgroundColor: hasScore
                      ? dna.primarySoft
                      : dna.surfaceMuted,
                ),
                Text(dim.coverageText, style: context.textStyles.bodySmall),
              ],
            ),
            const SizedBox(height: 6),
            Text(dim.insight, style: context.textStyles.bodyMedium),
            const SizedBox(height: 4),
            Text(
              'Method: ${dim.formulaSummary}',
              style: context.textStyles.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _OpeningsTab extends StatelessWidget {
  const _OpeningsTab({
    required this.games,
    required this.colorFilter,
    required this.onColorChanged,
  });

  final List<GameRecord> games;
  final String colorFilter;
  final ValueChanged<String> onColorChanged;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    final stats = AnalyticsEngine.summarize(games);
    final list = colorFilter == 'white'
        ? stats.whiteOpenings
        : (colorFilter == 'black' ? stats.blackOpenings : stats.openings);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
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
        const SizedBox(height: 12),
        if (stats.focusOpening != null && colorFilter == 'all') ...[
          DnaSurface(
            color: dna.accentSoft,
            borderColor: dna.accent.withValues(alpha: 0.35),
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.lightbulb_outline_rounded,
                  color: dna.accent,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Worth reviewing: ${stats.focusOpening!.label} (${stats.focusOpening!.winRate.toStringAsFixed(0)}% wins in ${stats.focusOpening!.games} games). Win rate alone does not prove an opening is bad — inspect early mistakes first.',
                    style: context.textStyles.bodyMedium?.copyWith(
                      color: dna.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        ...list
            .take(25)
            .map(
              (op) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: DnaSurface(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (op.eco != null && op.eco!.isNotEmpty) ...[
                            DnaTag(label: op.eco!, color: dna.primary),
                            const SizedBox(width: 8),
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
                              label: 'Low sample',
                              color: dna.inkMuted,
                              backgroundColor: dna.surfaceMuted,
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      WdlBar(
                        wins: op.wins,
                        draws: op.draws,
                        losses: op.losses,
                        height: 7,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${op.games} games · ${op.wins}W ${op.draws}D ${op.losses}L · ${op.winRate.toStringAsFixed(0)}% win rate',
                        style: context.textStyles.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
            ),
      ],
    );
  }
}

class _GamesTab extends StatelessWidget {
  const _GamesTab({
    required this.games,
    required this.filter,
    required this.onFilterChanged,
  });

  final List<GameRecord> games;
  final String filter;
  final ValueChanged<String> onFilterChanged;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    final filtered = games.where((g) {
      if (filter == 'analyzed') return g.isAnalyzed;
      if (filter == 'wins') return g.result == 'win';
      if (filter == 'losses') return g.result == 'loss';
      return true;
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final f in const [
                ('all', 'All'),
                ('analyzed', 'Analyzed'),
                ('wins', 'Wins'),
                ('losses', 'Losses'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(f.$2),
                    selected: filter == f.$1,
                    onSelected: (_) => onFilterChanged(f.$1),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          const DnaEmptyState(
            icon: Icons.filter_list_off_rounded,
            title: 'No matching games',
            message: 'Adjust the filter above or import more games.',
          )
        else
          ...filtered.take(100).map((g) {
            final resCol = g.result == 'win'
                ? dna.win
                : (g.result == 'draw' ? dna.draw : dna.loss);
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: DnaSurface(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                onTap: () => context.push('/review/${g.id}'),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: resCol.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        g.result[0].toUpperCase(),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: resCol,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'vs ${g.opponentName}${g.opponentRating != null ? ' (${g.opponentRating})' : ''}',
                            style: context.textStyles.titleMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            '${g.openingFamily} · ${g.moveCount} moves · ${Formatters.capitalize(g.speed)}',
                            style: context.textStyles.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    if (g.isAnalyzed)
                      DnaTag(
                        label:
                            '${g.playerAccuracy?.toStringAsFixed(0) ?? '—'}%',
                      )
                    else
                      Text(
                        'Review',
                        style: context.textStyles.labelMedium?.copyWith(
                          color: dna.primary,
                        ),
                      ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}
