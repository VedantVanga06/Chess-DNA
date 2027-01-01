import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/chess/chess_utils.dart';
import '../../core/models/domain_models.dart';
import '../../core/state/app_providers.dart';
import '../../core/theme/board_themes.dart';
import '../../core/theme/brand_mark.dart';
import '../../core/theme/chess_dna_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/main_scaffold.dart';
import '../analyze/domain/analytics_engine.dart';
import '../analyze/presentation/bulk_analysis_sheet.dart';
import '../learn/data/curriculum_data.dart';

/// Action-first personal chess headquarters.
/// Designed so rating, progress, primary next action, daily puzzle, and
/// game needing review are legible immediately without textbook scrolling.
class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  int _nextMilestone(int rating) {
    if (rating < 600) return 600;
    if (rating < 800) return 800;
    if (rating < 1000) return 1000;
    return ((rating ~/ 100) + 1) * 100;
  }

  int _milestoneFloor(int target) {
    if (target <= 600) return 400;
    if (target <= 800) return 600;
    if (target <= 1000) return 800;
    return target - 100;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dna = context.dna;
    final settings = ref.watch(settingsProvider);
    final analytics = ref.watch(analyticsSummaryProvider).value;
    final progress = ref.watch(progressSnapshotProvider).value;
    final dailyPuzzleAsync = ref.watch(personalizedDailyPuzzleProvider);
    final planAsync = ref.watch(coachPlanProvider);
    final games = ref.watch(allGamesProvider).value ?? const <GameRecord>[];
    final lp = ref.watch(lessonProgressProvider).value ?? const {};
    final bulk = ref.watch(bulkAnalysisProvider);

    final streak = progress?.currentStreakDays ?? 0;
    final todayMin = progress?.todayMinutes ?? 0;
    final targetMin = settings.dailyMinutes;
    final goalFrac = targetMin > 0
        ? (todayMin / targetMin).clamp(0.0, 1.0)
        : 0.0;

    // Derive primary current rating + delta from newest speed with >= 1 rated point
    final (ratingSpeed, latestSeries) = _primaryRatingSeries(analytics);
    final currentRating = latestSeries?.last.rating;
    final ratingDelta = (latestSeries != null && latestSeries.length >= 2)
        ? latestSeries.last.rating - latestSeries.first.rating
        : null;

    // Prefer latest unanalyzed loss as the game needing review
    final reviewGame =
        games.where((g) => !g.isAnalyzed && g.result == 'loss').firstOrNull ??
        games.where((g) => !g.isAnalyzed).firstOrNull ??
        games.firstOrNull;

    final nextLesson = ChessCurriculum.lessons.firstWhere(
      (l) => lp[l.id]?.isCompleted != true,
      orElse: () => ChessCurriculum.lessons.first,
    );

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: Row(
          children: [
            const ChessDnaBrandMark(size: 24),
            const SizedBox(width: 8),
            Text(
              'Chess DNA',
              style: context.textStyles.titleLarge?.copyWith(fontSize: 17.5),
            ),
            if (streak > 0) ...[
              const SizedBox(width: 8),
              DnaTag(
                label: '${streak}d',
                icon: Icons.local_fire_department_rounded,
                color: dna.accent,
                backgroundColor: dna.accentSoft,
              ),
            ],
          ],
        ),
        actions: [
          if (bulk.isRunning || bulk.pendingGames > 0)
            IconButton(
              tooltip: 'Analysis queue',
              onPressed: () => showBulkAnalysisSheet(context, allGames: games),
              icon: Icon(
                Icons.memory_rounded,
                size: 20,
                color: bulk.isRunning ? dna.win : dna.accent,
              ),
            ),
          const TopBarActions(),
        ],
      ),
      body: RefreshIndicator(
        color: dna.primary,
        onRefresh: () async => ref.read(dataVersionProvider.notifier).bump(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
          children: [
            // Compact Rating + Milestone + Daily Goal bar (open canvas!)
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (currentRating != null) ...[
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${Formatters.capitalize(ratingSpeed)} rating',
                        style: context.textStyles.bodySmall,
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            '$currentRating',
                            style: context.textStyles.displaySmall,
                          ),
                          if (ratingDelta != null) ...[
                            const SizedBox(width: 6),
                            Text(
                              '${ratingDelta >= 0 ? '+' : ''}$ratingDelta',
                              style: context.textStyles.labelMedium?.copyWith(
                                color: ratingDelta >= 0 ? dna.win : dna.loss,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ] else ...[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          settings.playerDisplayName.trim().isNotEmpty
                              ? 'Ready, ${settings.playerDisplayName.trim()}'
                              : 'Ready to train',
                          style: context.textStyles.headlineMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          'Import games to track rating trends',
                          style: context.textStyles.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
                if (currentRating != null) const Spacer(),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '$todayMin / $targetMin min',
                      style: context.textStyles.labelLarge?.copyWith(
                        color: goalFrac >= 1.0 ? dna.win : dna.ink,
                      ),
                    ),
                    Text('Daily goal', style: context.textStyles.bodySmall),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: goalFrac,
                minHeight: 5,
                backgroundColor: dna.surfaceMuted,
                valueColor: AlwaysStoppedAnimation(
                  goalFrac >= 1.0 ? dna.win : dna.primary,
                ),
              ),
            ),

            // Milestone strip if player has a rating
            if (currentRating != null) ...[
              const SizedBox(height: 6),
              Builder(
                builder: (_) {
                  final nextM = _nextMilestone(currentRating);
                  final floor = _milestoneFloor(nextM);
                  final frac = ((currentRating - floor) / (nextM - floor))
                      .clamp(0.0, 1.0);
                  return Row(
                    children: [
                      Text(
                        'Next milestone: $nextM',
                        style: context.textStyles.bodySmall?.copyWith(
                          color: dna.inkSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: frac,
                            minHeight: 3,
                            backgroundColor: dna.surfaceMuted,
                            valueColor: AlwaysStoppedAnimation(dna.accent),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${nextM - currentRating} pts',
                        style: context.textStyles.bodySmall,
                      ),
                    ],
                  );
                },
              ),
            ],

            const SizedBox(height: 12),

            // Live bulk-analysis banner if running/paused
            if (bulk.isRunning || bulk.pendingGames > 0) ...[
              DnaSurface(
                color: dna.primarySoft,
                borderColor: dna.primary.withValues(alpha: 0.3),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                onTap: () => showBulkAnalysisSheet(context, allGames: games),
                child: Row(
                  children: [
                    Icon(
                      bulk.isRunning
                          ? Icons.memory_rounded
                          : Icons.pause_circle_outline_rounded,
                      size: 18,
                      color: dna.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        bulk.isRunning
                            ? 'Analyzing ${bulk.completedGames}/${bulk.totalQueuedGames} · move ${bulk.currentPly}/${bulk.currentTotalPlies}'
                            : '${bulk.pendingGames} queued ${bulk.pendingGames == 1 ? 'game' : 'games'} paused — tap to resume',
                        style: context.textStyles.labelMedium?.copyWith(
                          color: dna.ink,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, size: 18),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],

            // ONE prominent Continue Training focal action block
            planAsync.when(
              loading: () => const DnaSurface(
                child: DnaLoadingBlock(label: 'Preparing focus…'),
              ),
              error: (e, _) => DnaErrorState(message: e.toString()),
              data: (plan) {
                final primaryTask = plan.dailyTasks.firstOrNull;
                return Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: dna.heroStart,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'CONTINUE TRAINING',
                            style: context.textStyles.labelSmall?.copyWith(
                              color: const Color(0xFFE0C07F),
                              letterSpacing: 1.0,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${plan.durationMinutes} min routine',
                            style: context.textStyles.bodySmall?.copyWith(
                              color: const Color(0xFFBFCFC7),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        primaryTask?.title ?? plan.headline,
                        style: context.textStyles.headlineSmall?.copyWith(
                          color: const Color(0xFFF6F4EE),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        primaryTask?.whyRecommended ?? plan.prioritySummary,
                        style: context.textStyles.bodyMedium?.copyWith(
                          color: const Color(0xFFC9D8D0),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () {
                                if (primaryTask != null) {
                                  context.push(primaryTask.route);
                                } else {
                                  context.go('/practice');
                                }
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFF5F3EE),
                                foregroundColor: const Color(0xFF143D2C),
                              ),
                              icon: const Icon(
                                Icons.play_arrow_rounded,
                                size: 20,
                              ),
                              label: Text(
                                primaryTask != null
                                    ? 'Start · ${primaryTask.minutes} min'
                                    : 'Begin practice',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.outlined(
                            tooltip: 'View full plan',
                            style: IconButton.styleFrom(
                              foregroundColor: const Color(0xFFF5F3EE),
                              side: const BorderSide(color: Color(0x44F5F3EE)),
                              minimumSize: const Size(44, 44),
                            ),
                            onPressed: () => context.go('/coach'),
                            icon: const Icon(Icons.explore_outlined, size: 20),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),

            const SizedBox(height: 14),

            // Daily Puzzle playable preview card
            dailyPuzzleAsync.when(
              loading: () => const DnaSurface(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: DnaLoadingBlock(label: 'Loading puzzle…'),
              ),
              error: (_, _) => DnaSurface(
                onTap: () =>
                    context.push('/practice/solve?mode=personalized_daily'),
                child: Row(
                  children: [
                    Icon(Icons.extension_outlined, color: dna.primary),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text('Daily puzzle ready — tap to solve'),
                    ),
                    const Icon(Icons.chevron_right_rounded),
                  ],
                ),
              ),
              data: (puzzle) {
                if (puzzle == null) return const SizedBox.shrink();
                final boardPos = _positionAfterSetup(puzzle);
                return DnaSurface(
                  padding: const EdgeInsets.all(11),
                  onTap: () =>
                      context.push('/practice/solve?mode=personalized_daily'),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: StaticChessboard(
                          size: 82,
                          orientation: boardPos?.turn ?? Side.white,
                          fen: boardPos?.fen ?? puzzle.fen,
                          settings: StaticChessboardSettings(
                            colorScheme: settings.boardTheme.colorScheme,
                            pieceAssets: pieceSetFromName(settings.pieceSetName)
                                .assets,
                            enableCoordinates: false,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                EyebrowLabel(
                                  puzzle.source == 'lichess_daily'
                                      ? 'Lichess daily'
                                      : 'Daily for you',
                                ),
                                const Spacer(),
                                Text(
                                  '${puzzle.rating}',
                                  style: context.textStyles.labelMedium
                                      ?.copyWith(color: dna.inkMuted),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              puzzle.primaryThemeLabel,
                              style: context.textStyles.titleMedium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${boardPos?.turn == Side.black ? 'Black' : 'White'} to move',
                              style: context.textStyles.bodySmall,
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Text(
                                  'Solve now',
                                  style: context.textStyles.labelMedium
                                      ?.copyWith(
                                        color: dna.primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                                const SizedBox(width: 3),
                                Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 14,
                                  color: dna.primary,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),

            const SizedBox(height: 16),

            // Open-canvas Game Needing Review OR Import CTA
            if (reviewGame != null) ...[
              SectionHeader(
                title: reviewGame.isAnalyzed
                    ? 'Latest review'
                    : 'Game to review',
                actionLabel: games.any((g) => !g.isAnalyzed)
                    ? 'Bulk scan'
                    : 'All games',
                onAction: () => games.any((g) => !g.isAnalyzed)
                    ? showBulkAnalysisSheet(context, allGames: games)
                    : context.go('/analyze?tab=games'),
              ),
              const SizedBox(height: 6),
              _GameRow(
                game: reviewGame,
                actionLabel: reviewGame.isAnalyzed ? 'Open' : 'Analyze',
                onTap: () => context.push(
                  reviewGame.isAnalyzed
                      ? '/review/${reviewGame.id}'
                      : '/review/${reviewGame.id}?run=1',
                ),
              ),
              const SizedBox(height: 14),
            ] else ...[
              DnaSurface(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                onTap: () => context.push('/analyze/import'),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: dna.primarySoft,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(
                        Icons.download_rounded,
                        size: 18,
                        color: dna.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Import your games',
                            style: context.textStyles.titleMedium,
                          ),
                          Text(
                            'Chess.com, Lichess, or PGN · private on device',
                            style: context.textStyles.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    DnaTag(
                      label: 'Import',
                      color: dna.primary,
                      backgroundColor: dna.primarySoft,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            // Compact Weekly Activity + Form
            SectionHeader(
              title: 'This week',
              actionLabel: 'Progress',
              onAction: () => context.push('/progress'),
            ),
            const SizedBox(height: 8),
            WeeklyActivityStrip(
              heatmapCounts: progress?.heatmapCounts ?? const {},
            ),
            if (analytics != null && analytics.totalGames > 0) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Text(
                    '${analytics.analyzedCount}/${analytics.totalGames} analyzed',
                    style: context.textStyles.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: dna.inkSecondary,
                    ),
                  ),
                  const Spacer(),
                  ...analytics.recentForm.take(7).map((r) {
                    final col = r == 'W'
                        ? dna.win
                        : (r == 'D' ? dna.draw : dna.loss);
                    return Container(
                      width: 19,
                      height: 19,
                      margin: const EdgeInsets.only(left: 3),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: col.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        r,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: col,
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ],

            const SizedBox(height: 16),

            // Open-canvas Next Lesson row
            SectionHeader(
              title: 'Next lesson',
              actionLabel: 'Curriculum',
              onAction: () => context.go('/learn'),
            ),
            const SizedBox(height: 4),
            InkWell(
              onTap: () => context.push('/learn/lesson/${nextLesson.id}'),
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: dna.primarySoft,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        'L${nextLesson.level}',
                        style: context.textStyles.labelMedium?.copyWith(
                          color: dna.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            nextLesson.title,
                            style: context.textStyles.titleMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            '${nextLesson.levelTitle} · ${nextLesson.estimatedMinutes} min',
                            style: context.textStyles.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.play_arrow_rounded,
                      color: dna.primary,
                      size: 22,
                    ),
                  ],
                ),
              ),
            ),

            if (games.length > 1) ...[
              const SizedBox(height: 12),
              SectionHeader(
                title: 'Recent games',
                actionLabel: 'See all',
                onAction: () => context.go('/analyze?tab=games'),
              ),
              const SizedBox(height: 4),
              DnaListGroup(
                children: games
                    .take(3)
                    .map(
                      (g) => _GameRow(
                        game: g,
                        onTap: () => context.push('/review/${g.id}'),
                      ),
                    )
                    .toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static (String, List<RatingPoint>?) _primaryRatingSeries(
    AnalyticsSummary? stats,
  ) {
    if (stats == null || stats.ratingSeriesBySpeed.isEmpty) {
      return ('rapid', null);
    }
    // Pick the speed with the most imported rated games so it matches the player's main pool.
    String bestKey = stats.ratingSeriesBySpeed.keys.first;
    var bestLen = 0;
    stats.ratingSeriesBySpeed.forEach((k, v) {
      if (v.length > bestLen) {
        bestLen = v.length;
        bestKey = k;
      }
    });
    return (bestKey, stats.ratingSeriesBySpeed[bestKey]);
  }

  static Position? _positionAfterSetup(PuzzleRecord puzzle) {
    final pos = tryParseFen(puzzle.fen);
    if (pos == null) return null;
    if (puzzle.setupMoveUci == null) return pos;
    final setup = parseLegalUci(pos, puzzle.setupMoveUci!);
    return setup != null ? pos.play(setup) : pos;
  }
}

class _GameRow extends StatelessWidget {
  const _GameRow({
    required this.game,
    required this.onTap,
    this.actionLabel,
  });

  final GameRecord game;
  final VoidCallback onTap;
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    final color = game.result == 'win'
        ? dna.win
        : (game.result == 'draw' ? dna.draw : dna.loss);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Text(
                game.result[0].toUpperCase(),
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: color,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'vs ${game.opponentName}${game.opponentRating != null ? ' (${game.opponentRating})' : ''}',
                    style: context.textStyles.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${game.openingFamily} · ${Formatters.capitalize(game.speed)} · ${Formatters.relativeTime(game.playedAt)}',
                    style: context.textStyles.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (game.isAnalyzed)
              DnaTag(
                label: '${game.playerAccuracy?.toStringAsFixed(0) ?? '—'}%',
                color: dna.primary,
              )
            else if (actionLabel != null)
              DnaTag(
                label: actionLabel!,
                color: dna.primary,
                backgroundColor: dna.primarySoft,
              )
            else
              Icon(Icons.chevron_right_rounded, size: 18, color: dna.inkMuted),
          ],
        ),
      ),
    );
  }
}
