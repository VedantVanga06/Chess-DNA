import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/state/app_providers.dart';
import '../../../core/theme/chess_dna_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/main_scaffold.dart';
import '../domain/coach_engine.dart';

/// V0.2 Coach screen: exact duration budget control, non-clipping goal selector,
/// interactive task completion tracking, beginner-aware guidance, and weekly plan.
class CoachScreen extends ConsumerWidget {
  const CoachScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dna = context.dna;
    final settings = ref.watch(settingsProvider);
    final planAsync = ref.watch(coachPlanProvider);
    final completedIds =
        ref.watch(coachCompletedTasksProvider).value ?? const <String>{};

    return Scaffold(
      appBar: AppBar(
        title: const Text('Coach'),
        actions: const [TopBarActions()],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 28),
        children: [
          // Single-row compact time budget selector (never wraps awkwardly)
          Text('Daily time budget', style: context.textStyles.titleSmall),
          const SizedBox(height: 6),
          Row(
            children: [5, 10, 15, 20, 30].map((m) {
              final selected = settings.dailyMinutes == m;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: m == 30 ? 0 : 6),
                  child: InkWell(
                    onTap: () => ref
                        .read(settingsProvider.notifier)
                        .patch((s) => s.copyWith(dailyMinutes: m)),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected ? dna.primary : dna.surfaceMuted,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${m}m',
                        style: context.textStyles.labelMedium?.copyWith(
                          color: selected ? dna.onPrimary : dna.inkSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),

          // Non-clipping wrapped goal chips
          Text('Improvement goal', style: context.textStyles.titleSmall),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: CoachGoal.values.map((g) {
              return ChoiceChip(
                label: Text(g.label),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                selected: settings.coachGoal == g,
                onSelected: (_) => ref
                    .read(settingsProvider.notifier)
                    .patch((s) => s.copyWith(coachGoal: g)),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),

          planAsync.when(
            loading: () => const DnaLoadingBlock(label: 'Building your plan…'),
            error: (e, _) => DnaErrorState(message: e.toString()),
            data: (plan) {
              final doneMinutes = plan.dailyTasks
                  .where((t) => completedIds.contains(t.id))
                  .fold<int>(0, (s, t) => s + t.minutes);

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DnaSurface(
                    color: dna.primarySoft,
                    borderColor: dna.primary.withValues(alpha: 0.25),
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            EyebrowLabel(
                              plan.isBeginnerTier
                                  ? 'Beginner focus'
                                  : 'Today’s focus',
                              color: dna.primary,
                            ),
                            const Spacer(),
                            DnaTag(
                              label:
                                  '$doneMinutes/${plan.totalTaskMinutes}m done',
                              color: dna.primary,
                              backgroundColor: dna.surface,
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          plan.headline,
                          style: context.textStyles.headlineSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          plan.prioritySummary,
                          style: context.textStyles.bodyMedium?.copyWith(
                            color: dna.ink,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          plan.evidenceNote,
                          style: context.textStyles.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  SectionHeader(
                    title: 'Today’s ${plan.totalTaskMinutes}-minute plan',
                    subtitle:
                        '${plan.dailyTasks.length} ${plan.dailyTasks.length == 1 ? 'step' : 'steps'} · ${plan.dailyTasks.map((t) => '${t.minutes}m').join(' + ')}',
                  ),
                  const SizedBox(height: 6),
                  DnaListGroup(
                    children: plan.dailyTasks.map((t) {
                      final isDone = completedIds.contains(t.id);
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            IconButton(
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 32,
                                minHeight: 32,
                              ),
                              tooltip: isDone
                                  ? 'Mark incomplete'
                                  : 'Mark complete',
                              onPressed: () async {
                                await ref
                                    .read(progressRepositoryProvider)
                                    .toggleCoachTaskCompleted(
                                      t.id,
                                      durationMinutes: t.minutes,
                                    );
                                ref.read(dataVersionProvider.notifier).bump();
                              },
                              icon: Icon(
                                isDone
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                color: isDone ? dna.win : dna.inkMuted,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: InkWell(
                                onTap: () => context.push(t.route),
                                borderRadius: BorderRadius.circular(8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          _iconFor(t.type),
                                          size: 16,
                                          color: isDone
                                              ? dna.win
                                              : dna.primary,
                                        ),
                                        const SizedBox(width: 5),
                                        Expanded(
                                          child: Text(
                                            t.title,
                                            style: context
                                                .textStyles
                                                .titleMedium
                                                ?.copyWith(
                                                  decoration: isDone
                                                      ? TextDecoration
                                                            .lineThrough
                                                      : null,
                                                ),
                                          ),
                                        ),
                                        DnaTag(label: '${t.minutes} min'),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      t.whyRecommended,
                                      style: context.textStyles.bodySmall,
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'Start session →',
                                      style: context.textStyles.labelMedium
                                          ?.copyWith(
                                            color: dna.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  const SectionHeader(title: 'Weekly improvement targets'),
                  const SizedBox(height: 6),
                  ...plan.weeklyFocus.map(
                    (item) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Container(
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                color: dna.accent,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              item,
                              style: context.textStyles.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Built privately on your device from your games, puzzles, and lessons.',
                    style: context.textStyles.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  static IconData _iconFor(CoachTaskType type) => switch (type) {
    CoachTaskType.puzzle => Icons.extension_outlined,
    CoachTaskType.lesson => Icons.menu_book_outlined,
    CoachTaskType.review => Icons.memory_rounded,
    CoachTaskType.opening => Icons.account_tree_outlined,
  };
}
