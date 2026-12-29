import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/state/app_providers.dart';
import '../../../core/theme/chess_dna_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/main_scaffold.dart';
import '../data/curriculum_data.dart';

class LearnScreen extends ConsumerWidget {
  const LearnScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dna = context.dna;
    final progressMap = ref.watch(lessonProgressProvider).value ?? const {};
    final total = ChessCurriculum.lessons.length;
    final doneCount = ChessCurriculum.lessons
        .where((l) => progressMap[l.id]?.isCompleted == true)
        .length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Learn'),
        actions: const [TopBarActions()],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          DnaSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const EyebrowLabel('Structured curriculum'),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$doneCount of $total lessons completed',
                        style: context.textStyles.titleLarge,
                      ),
                    ),
                    Text(
                      '${((doneCount / total) * 100).round()}%',
                      style: context.textStyles.labelLarge?.copyWith(
                        color: dna.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: doneCount / total,
                    minHeight: 7,
                    backgroundColor: dna.surfaceMuted,
                    valueColor: AlwaysStoppedAnimation(dna.primary),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'All interactive board examples and quiz solutions are bundled offline and legally validated.',
                  style: context.textStyles.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          for (var level = 1; level <= 6; level++) ...[
            Builder(
              builder: (context) {
                final list = ChessCurriculum.byLevel(level);
                final levelDone = list
                    .where((l) => progressMap[l.id]?.isCompleted == true)
                    .length;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Level $level · ${ChessCurriculum.levelTitles[level - 1]}',
                          style: context.textStyles.titleLarge,
                        ),
                        const Spacer(),
                        Text(
                          '$levelDone/${list.length}',
                          style: context.textStyles.labelMedium?.copyWith(
                            color: dna.inkMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ...list.map((lesson) {
                      final rec = progressMap[lesson.id];
                      final completed = rec?.isCompleted == true;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: DnaSurface(
                          padding: const EdgeInsets.all(14),
                          onTap: () =>
                              context.push('/learn/lesson/${lesson.id}'),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: completed
                                      ? dna.win.withValues(alpha: 0.14)
                                      : dna.primarySoft,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  completed
                                      ? Icons.check_rounded
                                      : Icons.play_arrow_rounded,
                                  color: completed ? dna.win : dna.primary,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      lesson.title,
                                      style: context.textStyles.titleMedium,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${lesson.steps.length} guided positions · ${lesson.estimatedMinutes} min',
                                      style: context.textStyles.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                color: dna.inkMuted,
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                    const SizedBox(height: 14),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
