import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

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
                        caption: 'Sessions',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const SectionHeader(
                title: '12-week activity calendar',
                subtitle: 'Tap any square to see that day’s training',
              ),
              const SizedBox(height: 10),
              DnaSurface(
                padding: const EdgeInsets.all(14),
                child: _HeatmapGrid(
                  counts: snap.heatmapCounts,
                  summaries: snap.daySummaries,
                ),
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

class _HeatmapGrid extends StatefulWidget {
  const _HeatmapGrid({required this.counts, required this.summaries});
  final Map<String, int> counts;
  final Map<String, DayActivitySummary> summaries;

  @override
  State<_HeatmapGrid> createState() => _HeatmapGridState();
}

class _HeatmapGridState extends State<_HeatmapGrid> {
  DateTime? _selectedDate;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
  }

  static String _labelForType(String type, int count) {
    final s = count == 1 ? '' : 's';
    return switch (type) {
      'puzzle' => '$count puzzle$s',
      'lesson' => '$count lesson$s',
      'analysis' => '$count game$s analyzed',
      'coach_task' => '$count coach task$s',
      'import' => '$count import$s',
      _ => '$count session$s',
    };
  }

  Color _fillForCount(ChessDnaPalette dna, int cnt) {
    if (cnt == 0) return dna.surfaceMuted;
    if (cnt <= 2) return dna.primary.withValues(alpha: 0.35);
    if (cnt <= 5) return dna.primary.withValues(alpha: 0.65);
    return dna.primary;
  }

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // Align grid cleanly to Monday–Sunday weeks ending in today's week.
    final thisMonday = today.subtract(Duration(days: today.weekday - 1));
    const cols = 12;
    const gap = 3.5;
    const dayAxisW = 18.0;
    const weekdayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final startMonday = thisMonday.subtract(const Duration(days: (cols - 1) * 7));

    // Precompute unique month labels aligned to the first column containing each month.
    int? lastMonth;
    final monthLabels = List<String>.generate(cols, (c) {
      final colStart = startMonday.add(Duration(days: c * 7));
      final colEnd = colStart.add(const Duration(days: 6));
      final month = (c == 0)
          ? colStart.month
          : (colEnd.month != colStart.month && colEnd.day >= 4
                ? colEnd.month
                : colStart.month);
      if (month == lastMonth) return '';
      lastMonth = month;
      final labelDate = (month == colEnd.month) ? colEnd : colStart;
      return DateFormat.MMM().format(labelDate);
    });

    final selectedKey = _selectedDate != null
        ? Formatters.dayKey(_selectedDate!)
        : Formatters.dayKey(today);
    final selectedSummary = widget.summaries[selectedKey];
    final selectedDateObj = _selectedDate ?? today;

    return LayoutBuilder(
      builder: (context, constraints) {
        final gridW = (constraints.maxWidth - dayAxisW - 4).clamp(120.0, 600.0);
        final cell = ((gridW - gap * (cols - 1)) / cols).clamp(10.0, 24.0);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Month headers aligned to week columns (bounded Stack prevents OverflowBox NaN)
            Padding(
              padding: const EdgeInsets.only(left: dayAxisW + 4, bottom: 4),
              child: SizedBox(
                height: 14,
                width: gridW,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (var c = 0; c < cols; c++)
                      if (monthLabels[c].isNotEmpty)
                        Positioned(
                          left: cols > 1
                              ? (c * (gridW - cell) / (cols - 1))
                                    .clamp(0.0, (gridW - 28.0).clamp(0.0, gridW))
                              : 0.0,
                          top: 0,
                          child: Text(
                            monthLabels[c],
                            maxLines: 1,
                            softWrap: false,
                            style: context.textStyles.bodySmall?.copyWith(
                              fontSize: 10,
                              height: 1.2,
                              color: dna.inkMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Weekday axis labels (M / W / F / S)
                SizedBox(
                  width: dayAxisW,
                  child: Column(
                    children: List.generate(7, (r) {
                      final show = r == 0 || r == 2 || r == 4 || r == 6;
                      return Container(
                        height: cell,
                        margin: const EdgeInsets.only(bottom: gap),
                        alignment: Alignment.centerLeft,
                        child: Text(
                          show ? weekdayLabels[r] : '',
                          style: context.textStyles.bodySmall?.copyWith(
                            fontSize: 9.5,
                            color: dna.inkMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      );
                    }),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List.generate(cols, (c) {
                      final colStart = startMonday.add(Duration(days: c * 7));
                      return Column(
                        children: List.generate(7, (r) {
                          final dt = colStart.add(Duration(days: r));
                          final isFuture = dt.isAfter(today);
                          final dk = Formatters.dayKey(dt);
                          final cnt = widget.counts[dk] ?? 0;
                          final isSelected = dk == selectedKey;
                          final isToday = dk == Formatters.dayKey(today);
                          final fill = isFuture
                              ? Colors.transparent
                              : _fillForCount(dna, cnt);
                          return GestureDetector(
                            onTap: isFuture
                                ? null
                                : () => setState(() => _selectedDate = dt),
                            child: Container(
                              width: cell,
                              height: cell,
                              margin: const EdgeInsets.only(bottom: gap),
                              decoration: BoxDecoration(
                                color: fill,
                                borderRadius: BorderRadius.circular(4),
                                border: isFuture
                                    ? null
                                    : (isSelected
                                          ? Border.all(
                                              color: dna.accent,
                                              width: 1.8,
                                            )
                                          : (isToday
                                                ? Border.all(
                                                    color: dna.primary
                                                        .withValues(alpha: 0.7),
                                                    width: 1.2,
                                                  )
                                                : null)),
                              ),
                            ),
                          );
                        }),
                      );
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            // Clear legend
            Row(
              children: [
                Text(
                  '12 weeks',
                  style: context.textStyles.bodySmall?.copyWith(fontSize: 10.5),
                ),
                const Spacer(),
                Text(
                  'Less',
                  style: context.textStyles.bodySmall?.copyWith(fontSize: 10.5),
                ),
                const SizedBox(width: 5),
                for (final sample in const [0, 1, 3, 6])
                  Container(
                    width: 11,
                    height: 11,
                    margin: const EdgeInsets.only(right: 3),
                    decoration: BoxDecoration(
                      color: _fillForCount(dna, sample),
                      borderRadius: BorderRadius.circular(2.5),
                    ),
                  ),
                const SizedBox(width: 2),
                Text(
                  'More',
                  style: context.textStyles.bodySmall?.copyWith(fontSize: 10.5),
                ),
              ],
            ),
            const Divider(height: 18),
            // Selected day detail panel
            Row(
              children: [
                Expanded(
                  child: Text(
                    DateFormat('EEE, MMM d').format(selectedDateObj) +
                        (selectedKey == Formatters.dayKey(today)
                            ? ' · Today'
                            : ''),
                    style: context.textStyles.titleSmall,
                  ),
                ),
                if (selectedSummary != null)
                  DnaTag(
                    label: selectedSummary.minutes > 0
                        ? '${selectedSummary.minutes} min'
                        : '${selectedSummary.totalCount} logged',
                    color: dna.primary,
                    backgroundColor: dna.primarySoft,
                  ),
              ],
            ),
            const SizedBox(height: 5),
            if (selectedSummary == null)
              Text(
                'No logged training on this day.',
                style: context.textStyles.bodySmall,
              )
            else
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: selectedSummary.byType.entries
                    .map(
                      (e) => DnaTag(
                        label: _labelForType(e.key, e.value),
                        color: dna.inkSecondary,
                        backgroundColor: dna.surfaceMuted,
                      ),
                    )
                    .toList(),
              ),
          ],
        );
      },
    );
  }
}
