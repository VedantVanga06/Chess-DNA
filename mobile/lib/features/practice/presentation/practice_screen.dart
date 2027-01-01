import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/models/domain_models.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/chess_dna_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/main_scaffold.dart';

const List<String> _featuredThemes = featuredPuzzleThemes;

class PracticeScreen extends ConsumerWidget {
  const PracticeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dna = context.dna;
    final settings = ref.watch(settingsProvider);
    final statsAsync = ref.watch(puzzleStatsProvider);
    final counts =
        ref.watch(puzzleThemeCountsProvider).value ?? const <String, int>{};
    final totalPuzzles = ref.watch(puzzleTotalCountProvider).value ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Practice'),
        actions: const [TopBarActions()],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 28),
        children: [
          DnaSurface(
            child: statsAsync.when(
              loading: () =>
                  const DnaLoadingBlock(label: 'Loading puzzle stats…'),
              error: (e, _) => DnaErrorState(message: e.toString()),
              data: (stats) {
                final provisional = stats.totalAttempts < 10;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        EyebrowLabel(
                          provisional ? 'Warming up' : 'Tactical profile',
                        ),
                        const Spacer(),
                        DnaTag(
                          label: totalPuzzles > 0
                              ? '$totalPuzzles offline'
                              : 'Offline pack',
                          color: dna.primary,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: MetricValue(
                            label: provisional ? 'Est. rating' : 'Rating',
                            value: provisional
                                ? '${settings.puzzleRating}?'
                                : '${settings.puzzleRating}',
                            caption: provisional
                                ? '${stats.totalAttempts}/10 warmup'
                                : 'Adaptive',
                            compact: true,
                          ),
                        ),
                        Expanded(
                          child: MetricValue(
                            label: 'Accuracy',
                            value: stats.totalAttempts == 0
                                ? '—'
                                : Formatters.pct(stats.accuracyPct),
                            valueColor: dna.win,
                            caption:
                                '${stats.solvedCount}/${stats.totalAttempts} solved',
                            compact: true,
                          ),
                        ),
                        Expanded(
                          child: MetricValue(
                            label: 'To review',
                            value: '${stats.dueReviewCount}',
                            caption: 'Missed',
                            compact: true,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () =>
                            context.push('/practice/solve?mode=adaptive'),
                        icon: const Icon(Icons.play_arrow_rounded, size: 20),
                        label: Text(
                          provisional
                              ? 'Start 5-puzzle warmup'
                              : 'Quick adaptive practice',
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 16),

          // Open-canvas focused session links
          const SectionHeader(title: 'Focused sessions'),
          const SizedBox(height: 4),
          DnaListGroup(
            children: [
              _SessionRow(
                icon: Icons.auto_awesome_outlined,
                title: 'Your daily puzzle',
                subtitle: 'Picked for your rating & weak motifs · works offline',
                onTap: () =>
                    context.push('/practice/solve?mode=personalized_daily'),
              ),
              _SessionRow(
                icon: Icons.wb_sunny_outlined,
                title: 'Lichess daily puzzle',
                subtitle: 'Today’s featured puzzle (cached offline after load)',
                onTap: () => context.push('/practice/solve?mode=daily'),
              ),
              _SessionRow(
                icon: Icons.replay_rounded,
                title: 'Mistake review',
                subtitle: statsAsync.value != null &&
                        statsAsync.value!.dueReviewCount > 0
                    ? '${statsAsync.value!.dueReviewCount} missed ${statsAsync.value!.dueReviewCount == 1 ? 'puzzle' : 'puzzles'} due for retry'
                    : 'No missed puzzles due right now',
                onTap: () => context.push('/practice/solve?mode=review'),
              ),
              _SessionRow(
                icon: Icons.person_search_outlined,
                title: 'Personal game puzzles',
                subtitle:
                    statsAsync.value != null && statsAsync.value!.personalCount > 0
                    ? '${statsAsync.value!.personalCount} saved ${statsAsync.value!.personalCount == 1 ? 'position' : 'positions'} from your games'
                    : 'Save any blunder during Game Review to practice here',
                onTap: () => context.push('/practice/solve?mode=personal'),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Difficulty tiers
          const SectionHeader(title: 'By difficulty'),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final d in const [
                ('beginner', 'Beginner', '< 1200'),
                ('intermediate', 'Club', '1200–1699'),
                ('advanced', 'Advanced', '1700+'),
              ]) ...[
                Expanded(
                  child: DnaSurface(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 10,
                    ),
                    color: dna.surfaceMuted,
                    bordered: false,
                    onTap: () =>
                        context.push('/practice/solve?difficulty=${d.$1}'),
                    child: Column(
                      children: [
                        Text(
                          d.$2,
                          style: context.textStyles.titleMedium,
                          maxLines: 1,
                        ),
                        Text(d.$3, style: context.textStyles.bodySmall),
                      ],
                    ),
                  ),
                ),
                if (d.$1 != 'advanced') const SizedBox(width: 8),
              ],
            ],
          ),

          const SizedBox(height: 16),

          // Tactical themes grid
          const SectionHeader(
            title: 'By tactical theme',
            subtitle: '3,600 offline puzzles · Lichess CC0',
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _featuredThemes.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.55,
            ),
            itemBuilder: (context, idx) {
              final tag = _featuredThemes[idx];
              final count = counts[tag];
              final acc = statsAsync.value?.themeAccuracy[tag];
              return DnaSurface(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 8,
                ),
                onTap: () => context.push('/practice/solve?theme=$tag'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      puzzleThemeDisplayName(tag),
                      style: context.textStyles.titleMedium?.copyWith(
                        fontSize: 13,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 1),
                    Text(
                      acc != null
                          ? '${acc.toStringAsFixed(0)}% · ${count ?? '—'} puzzles'
                          : '${count ?? '—'} puzzles',
                      style: context.textStyles.bodySmall,
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: dna.primarySoft,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, size: 18, color: dna.primary),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: context.textStyles.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    subtitle,
                    style: context.textStyles.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 18, color: dna.inkMuted),
          ],
        ),
      ),
    );
  }
}
