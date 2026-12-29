import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/chess/chess_utils.dart';
import '../../core/models/domain_models.dart';
import '../../core/state/app_providers.dart';
import '../../core/theme/board_themes.dart';
import '../../core/theme/brand_mark.dart';
import '../../core/theme/chess_dna_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/main_scaffold.dart';
import '../learn/data/curriculum_data.dart';

/// Home dashboard answering one clear question:
/// "What should I do today to become a better chess player?"
class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  String _greeting(String name) {
    final hour = DateTime.now().hour;
    final prefix = hour < 12
        ? 'Good morning'
        : (hour < 17 ? 'Good afternoon' : 'Good evening');
    return name.trim().isNotEmpty ? '$prefix, ${name.trim()}' : prefix;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dna = context.dna;
    final settings = ref.watch(settingsProvider);
    final analyticsAsync = ref.watch(analyticsSummaryProvider);
    final progressAsync = ref.watch(progressSnapshotProvider);
    final dailyPuzzleAsync = ref.watch(dailyPuzzleProvider);
    final planAsync = ref.watch(coachPlanProvider);
    final gamesAsync = ref.watch(allGamesProvider);
    final lessonsAsync = ref.watch(lessonProgressProvider);

    final streak = progressAsync.value?.currentStreakDays ?? 0;
    final todayMin = progressAsync.value?.todayMinutes ?? 0;
    final targetMin = settings.dailyMinutes;
    final goalFrac = targetMin > 0
        ? (todayMin / targetMin).clamp(0.0, 1.0)
        : 0.0;

    // Resolve continue lesson cleanly
    final lp = lessonsAsync.value ?? {};
    final nextLesson = ChessCurriculum.lessons.firstWhere(
      (l) => lp[l.id]?.isCompleted != true,
      orElse: () => ChessCurriculum.lessons.first,
    );

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: Row(
          children: [
            const ChessDnaBrandMark(size: 26),
            const SizedBox(width: 8),
            Text(
              'Chess DNA',
              style: context.textStyles.titleLarge?.copyWith(fontSize: 18.5),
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
        actions: const [TopBarActions()],
      ),
      body: RefreshIndicator(
        color: dna.primary,
        onRefresh: () async => ref.read(dataVersionProvider.notifier).bump(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            Text(
              _greeting(settings.playerDisplayName),
              style: context.textStyles.headlineMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Today’s study target: $todayMin of $targetMin min',
              style: context.textStyles.bodyMedium,
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: goalFrac,
                minHeight: 6,
                backgroundColor: dna.surfaceMuted,
                valueColor: AlwaysStoppedAnimation(dna.primary),
              ),
            ),
            const SizedBox(height: 18),

            // Hero Daily Objective card — clear single primary action
            planAsync.when(
              loading: () => const DnaSurface(
                padding: EdgeInsets.all(22),
                child: DnaLoadingBlock(label: 'Preparing today’s focus…'),
              ),
              error: (e, _) => DnaErrorState(message: e.toString()),
              data: (plan) {
                final primaryTask = plan.dailyTasks.firstOrNull;
                return Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [dna.heroStart, dna.heroEnd],
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'TODAY’S PRIORITY',
                            style: context.textStyles.labelSmall?.copyWith(
                              color: const Color(0xFFDDC185),
                              letterSpacing: 1.2,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${plan.durationMinutes} min plan',
                            style: context.textStyles.labelSmall?.copyWith(
                              color: const Color(0xFFC8D6CE),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        plan.headline,
                        style: context.textStyles.headlineSmall?.copyWith(
                          color: const Color(0xFFF7F4EE),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        primaryTask?.whyRecommended ?? plan.prioritySummary,
                        style: context.textStyles.bodyMedium?.copyWith(
                          color: const Color(0xFFD7E2DC),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton(
                              onPressed: () {
                                if (primaryTask != null) {
                                  context.push(primaryTask.route);
                                } else {
                                  context.go('/practice');
                                }
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFF6F3EC),
                                foregroundColor: const Color(0xFF1B4332),
                              ),
                              child: Text(
                                primaryTask != null
                                    ? 'Start · ${primaryTask.minutes} min'
                                    : 'Begin practice',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          IconButton.outlined(
                            tooltip: 'Full coach plan',
                            style: IconButton.styleFrom(
                              foregroundColor: const Color(0xFFF6F3EC),
                              side: const BorderSide(color: Color(0x55F6F3EC)),
                              minimumSize: const Size(48, 48),
                            ),
                            onPressed: () => context.go('/coach'),
                            icon: const Icon(Icons.explore_outlined, size: 21),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),

            const SizedBox(height: 22),

            // Daily Puzzle card with live static chessboard thumbnail
            const SectionHeader(title: 'Daily puzzle'),
            const SizedBox(height: 10),
            dailyPuzzleAsync.when(
              loading: () => const DnaSurface(
                child: DnaLoadingBlock(label: 'Loading puzzle…'),
              ),
              error: (_, _) => DnaSurface(
                onTap: () => context.push('/practice/solve?mode=adaptive'),
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Tactical warm-up ready offline'),
                  subtitle: Text('Open starter puzzle pack'),
                  trailing: Icon(Icons.chevron_right_rounded),
                ),
              ),
              data: (puzzle) {
                if (puzzle == null) {
                  return DnaEmptyState(
                    icon: Icons.extension_outlined,
                    title: 'Puzzle pack unavailable',
                    message: 'Open Practice to load or retry puzzle training.',
                    actionLabel: 'Open Practice',
                    onAction: () => context.go('/practice'),
                  );
                }
                final boardPos = _positionAfterSetup(puzzle);
                return DnaSurface(
                  padding: const EdgeInsets.all(14),
                  onTap: () => context.push('/practice/solve?mode=daily'),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: StaticChessboard(
                          size: 92,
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
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            EyebrowLabel(
                              puzzle.source == 'lichess_daily'
                                  ? 'Lichess daily'
                                  : 'Offline daily pick',
                            ),
                            const SizedBox(height: 4),
                            Text(
                              puzzle.primaryThemeLabel,
                              style: context.textStyles.titleMedium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${boardPos?.turn == Side.black ? 'Black' : 'White'} to move · Rating ${puzzle.rating}',
                              style: context.textStyles.bodySmall,
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Text(
                                  'Solve now',
                                  style: context.textStyles.labelLarge
                                      ?.copyWith(color: dna.primary),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 16,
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

            const SizedBox(height: 22),

            // Continue learning row
            SectionHeader(
              title: 'Continue learning',
              actionLabel: 'All lessons',
              onAction: () => context.go('/learn'),
            ),
            const SizedBox(height: 10),
            DnaSurface(
              padding: const EdgeInsets.all(14),
              onTap: () => context.push('/learn/lesson/${nextLesson.id}'),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: dna.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Text(
                        'L${nextLesson.level}',
                        style: context.textStyles.labelLarge?.copyWith(
                          color: dna.primary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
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
                        const SizedBox(height: 2),
                        Text(
                          '${nextLesson.levelTitle} · ${nextLesson.estimatedMinutes} min interactive',
                          style: context.textStyles.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.play_circle_outline_rounded,
                    color: dna.primary,
                    size: 26,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),

            // Performance snapshot (honest empty state if zero games imported!)
            SectionHeader(
              title: 'Your performance',
              actionLabel: analyticsAsync.value?.totalGames == 0
                  ? 'Import'
                  : 'Analyze',
              onAction: () => analyticsAsync.value?.totalGames == 0
                  ? context.push('/analyze/import')
                  : context.go('/analyze'),
            ),
            const SizedBox(height: 10),
            analyticsAsync.when(
              loading: () => const DnaSurface(child: DnaLoadingBlock()),
              error: (e, _) => DnaErrorState(message: e.toString()),
              data: (stats) {
                if (stats.totalGames == 0) {
                  return DnaEmptyState(
                    icon: Icons.analytics_outlined,
                    title: 'No games imported yet',
                    message: 'Connect your public Chess.com or Lichess username, or import a PGN file, to unlock opening insights, rating trends, and Stockfish review.',
                    actionLabel: 'Import games',
                    onAction: () => context.push('/analyze/import'),
                  );
                }
                return DnaSurface(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: MetricValue(
                              label: 'Games',
                              value: '${stats.totalGames}',
                              caption: '${stats.analyzedCount} analyzed',
                            ),
                          ),
                          Expanded(
                            child: MetricValue(
                              label: 'Win rate',
                              value: Formatters.pct(stats.winRate),
                              valueColor: dna.win,
                              caption:
                                  '${stats.wins}W · ${stats.draws}D · ${stats.losses}L',
                            ),
                          ),
                          Expanded(
                            child: MetricValue(
                              label: 'Accuracy',
                              value: stats.avgAccuracy != null
                                  ? Formatters.pct(
                                      stats.avgAccuracy!,
                                      decimals: 1,
                                    )
                                  : '—',
                              caption: stats.analyzedCount > 0
                                  ? 'Local engine'
                                  : 'Run review',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      WdlBar(
                        wins: stats.wins,
                        draws: stats.draws,
                        losses: stats.losses,
                      ),
                      if (stats.recentForm.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Text(
                              'Recent form',
                              style: context.textStyles.bodySmall,
                            ),
                            const Spacer(),
                            ...stats.recentForm.take(8).map((r) {
                              final col = r == 'W'
                                  ? dna.win
                                  : (r == 'D' ? dna.draw : dna.loss);
                              return Container(
                                width: 20,
                                height: 20,
                                margin: const EdgeInsets.only(left: 4),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: col.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Text(
                                  r,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: col,
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),

            // Quick access to recent games if present
            if ((gamesAsync.value?.isNotEmpty ?? false)) ...[
              const SizedBox(height: 22),
              SectionHeader(
                title: 'Recent games',
                actionLabel: 'See all',
                onAction: () => context.go('/analyze?tab=games'),
              ),
              const SizedBox(height: 8),
              ...gamesAsync.value!.take(3).map((g) => _RecentGameRow(game: g)),
            ],
          ],
        ),
      ),
    );
  }

  static Position? _positionAfterSetup(PuzzleRecord puzzle) {
    final pos = tryParseFen(puzzle.fen);
    if (pos == null) return null;
    if (puzzle.setupMoveUci == null) return pos;
    final setup = parseLegalUci(pos, puzzle.setupMoveUci!);
    return setup != null ? pos.play(setup) : pos;
  }
}

class _RecentGameRow extends StatelessWidget {
  const _RecentGameRow({required this.game});
  final GameRecord game;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    final color = game.result == 'win'
        ? dna.win
        : (game.result == 'draw' ? dna.draw : dna.loss);
    final label = game.result == 'win'
        ? 'Win'
        : (game.result == 'draw' ? 'Draw' : 'Loss');

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DnaSurface(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        onTap: () => context.push('/review/${game.id}'),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                label[0],
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: color,
                  fontSize: 14,
                ),
              ),
            ),
            const SizedBox(width: 12),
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
            if (game.isAnalyzed)
              DnaTag(
                label: '${game.playerAccuracy?.toStringAsFixed(0) ?? '—'}%',
                color: dna.primary,
              )
            else
              Icon(Icons.chevron_right_rounded, color: dna.inkMuted),
          ],
        ),
      ),
    );
  }
}
