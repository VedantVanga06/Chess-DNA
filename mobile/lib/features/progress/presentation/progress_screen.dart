import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/state/app_providers.dart';
import '../../../core/theme/chess_dna_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../learn/data/curriculum_data.dart';
import '../data/progress_repository.dart';

class ProgressScreen extends ConsumerWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dna = context.dna;
    final snapAsync = ref.watch(progressSnapshotProvider);
    final pStats = ref.watch(puzzleStatsProvider).value;
    final lessons = ref.watch(lessonProgressProvider).value ?? const {};
    final completedLessons = lessons.values.where((l) => l.isCompleted).length;
    final analyzed =
        ref.watch(analyticsSummaryProvider).value?.analyzedCount ?? 0;

    return Scaffold(
      appBar: AppBar(title: const Text('Progress & habits')),
      body: snapAsync.when(
        loading: () => const DnaLoadingBlock(label: 'Loading progress…'),
        error: (e, _) => Padding(
          padding: const EdgeInsets.all(16),
          child: DnaErrorState(message: e.toString()),
        ),
        data: (snap) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              DnaSurface(
                child: Row(
                  children: [
                    Expanded(
                      child: MetricValue(
                        label: 'Current streak',
                        value: '${snap.currentStreakDays}d',
                        valueColor: dna.accent,
                        caption: 'Best: ${snap.longestStreakDays}d',
                      ),
                    ),
                    Expanded(
                      child: MetricValue(
                        label: 'Today',
                        value: '${snap.todayMinutes}m',
                        caption: 'Active training',
                      ),
                    ),
                    Expanded(
                      child: MetricValue(
                        label: 'This week',
                        value: '${snap.weeklyActivities}',
                        caption: 'Completed logs',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const SectionHeader(
                title: '12-week activity calendar',
                subtitle: 'Every solved puzzle, lesson, or analyzed game lights a square',
              ),
              const SizedBox(height: 10),
              DnaSurface(
                padding: const EdgeInsets.all(14),
                child: _HeatmapGrid(counts: snap.heatmapCounts),
              ),
              const SizedBox(height: 18),
              const SectionHeader(title: 'Milestones'),
              const SizedBox(height: 10),
              DnaSurface(
                child: Row(
                  children: [
                    Expanded(
                      child: MetricValue(
                        label: 'Lessons',
                        value:
                            '$completedLessons/${ChessCurriculum.lessons.length}',
                      ),
                    ),
                    Expanded(
                      child: MetricValue(
                        label: 'Puzzles',
                        value: '${pStats?.totalAttempts ?? 0}',
                      ),
                    ),
                    Expanded(
                      child: MetricValue(label: 'Analyzed', value: '$analyzed'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const SectionHeader(title: 'Achievements'),
              const SizedBox(height: 10),
              ...ProgressRepository.allAchievements.map((a) {
                final unlocked = snap.unlockedAchievements.contains(a.id);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: DnaSurface(
                    padding: const EdgeInsets.all(14),
                    color: unlocked
                        ? dna.surface
                        : dna.surfaceMuted.withValues(alpha: 0.6),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: unlocked
                                ? dna.accentSoft
                                : dna.border.withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            unlocked
                                ? Icons.workspace_premium_rounded
                                : Icons.lock_outline_rounded,
                            color: unlocked ? dna.accent : dna.inkMuted,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                a.title,
                                style: context.textStyles.titleMedium?.copyWith(
                                  color: unlocked ? dna.ink : dna.inkMuted,
                                ),
                              ),
                              Text(
                                a.description,
                                style: context.textStyles.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        if (unlocked)
                          DnaTag(
                            label: 'Earned',
                            color: dna.win,
                            backgroundColor: dna.win.withValues(alpha: 0.12),
                          ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}

class _HeatmapGrid extends StatelessWidget {
  const _HeatmapGrid({required this.counts});
  final Map<String, int> counts;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    final today = DateTime.now();
    // 12 columns × 7 rows = 84 days
    return LayoutBuilder(
      builder: (context, constraints) {
        const cols = 12;
        const gap = 4.0;
        final cell = ((constraints.maxWidth - gap * (cols - 1)) / cols).clamp(
          12.0,
          26.0,
        );
        return Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(cols, (c) {
                return Column(
                  children: List.generate(7, (r) {
                    final daysAgo = (cols - 1 - c) * 7 + (6 - r);
                    final dt = today.subtract(Duration(days: daysAgo));
                    final cnt = counts[Formatters.dayKey(dt)] ?? 0;
                    final Color fill;
                    if (cnt == 0) {
                      fill = dna.surfaceMuted;
                    } else if (cnt <= 2) {
                      fill = dna.primary.withValues(alpha: 0.35);
                    } else if (cnt <= 5) {
                      fill = dna.primary.withValues(alpha: 0.65);
                    } else {
                      fill = dna.primary;
                    }
                    return Container(
                      width: cell,
                      height: cell,
                      margin: const EdgeInsets.only(bottom: gap),
                      decoration: BoxDecoration(
                        color: fill,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    );
                  }),
                );
              }),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('12 weeks ago', style: context.textStyles.bodySmall),
                Text('Today', style: context.textStyles.bodySmall),
              ],
            ),
          ],
        );
      },
    );
  }
}
