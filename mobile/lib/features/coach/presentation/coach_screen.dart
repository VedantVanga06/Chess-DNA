import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/state/app_providers.dart';
import '../../../core/theme/chess_dna_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/main_scaffold.dart';
import '../domain/coach_engine.dart';

class CoachScreen extends ConsumerWidget {
  const CoachScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dna = context.dna;
    final settings = ref.watch(settingsProvider);
    final planAsync = ref.watch(coachPlanProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Coach'),
        actions: const [TopBarActions()],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
        children: [
          // Time budget & goal controls
          DnaSurface(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Daily time budget', style: context.textStyles.titleSmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [5, 10, 15, 20, 30].map((m) {
                    return ChoiceChip(
                      label: Text('$m min'),
                      selected: settings.dailyMinutes == m,
                      onSelected: (_) => ref
                          .read(settingsProvider.notifier)
                          .patch((s) => s.copyWith(dailyMinutes: m)),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                Text('Improvement goal', style: context.textStyles.titleSmall),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: CoachGoal.values.map((g) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(g.label),
                          selected: settings.coachGoal == g,
                          onSelected: (_) => ref
                              .read(settingsProvider.notifier)
                              .patch((s) => s.copyWith(coachGoal: g)),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          planAsync.when(
            loading: () => const DnaLoadingBlock(label: 'Building your plan…'),
            error: (e, _) => DnaErrorState(message: e.toString()),
            data: (plan) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: dna.primarySoft,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: dna.primary.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      EyebrowLabel('Evidence-based focus', color: dna.primary),
                      const SizedBox(height: 6),
                      Text(
                        plan.headline,
                        style: context.textStyles.headlineSmall,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        plan.prioritySummary,
                        style: context.textStyles.bodyMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        plan.evidenceNote,
                        style: context.textStyles.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SectionHeader(
                  title: 'Today’s ${plan.durationMinutes}-minute routine',
                  subtitle: 'Every task explains why it was picked',
                ),
                const SizedBox(height: 10),
                ...plan.dailyTasks.map(
                  (t) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: DnaSurface(
                      padding: const EdgeInsets.all(14),
                      onTap: () => context.push(t.route),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                _iconFor(t.type),
                                size: 20,
                                color: dna.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  t.title,
                                  style: context.textStyles.titleMedium,
                                ),
                              ),
                              DnaTag(label: '${t.minutes} min'),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            t.whyRecommended,
                            style: context.textStyles.bodyMedium,
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Text(
                                'Start session',
                                style: context.textStyles.labelLarge?.copyWith(
                                  color: dna.primary,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.arrow_forward_rounded,
                                size: 15,
                                color: dna.primary,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const SectionHeader(title: 'Weekly improvement plan'),
                const SizedBox(height: 8),
                DnaSurface(
                  child: Column(
                    children: plan.weeklyFocus
                        .map(
                          (item) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Container(
                                    width: 6,
                                    height: 6,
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
                        )
                        .toList(),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Chess DNA coaching runs 100% locally with deterministic rules — no paid AI APIs or false rating promises.',
                  style: context.textStyles.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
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
