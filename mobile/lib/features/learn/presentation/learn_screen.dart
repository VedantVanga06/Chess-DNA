import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/state/app_providers.dart';
import '../../../core/theme/chess_dna_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/main_scaffold.dart';
import '../data/curriculum_data.dart';

/// V0.2 Interactive Chess Academy roadmap with resume badges and open-canvas rows.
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
    final nextLesson = ChessCurriculum.lessons.firstWhere(
      (l) => progressMap[l.id]?.isCompleted != true,
      orElse: () => ChessCurriculum.lessons.first,
    );
    final nextRec = progressMap[nextLesson.id];
    final resumeText =
        nextRec != null && !nextRec.isCompleted && nextRec.completedSteps > 0
        ? 'Resume · Step ${nextRec.lastPositionIndex + 1}/${nextLesson.steps.length}'
        : 'Continue lesson';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Learn'),
        actions: const [TopBarActions()],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 28),
        children: [
          DnaSurface(
            color: dna.heroStart,
            bordered: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'CHESS ACADEMY',
                      style: context.textStyles.labelSmall?.copyWith(
                        color: const Color(0xFFE0C07F),
                        letterSpacing: 1.0,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '$doneCount/$total complete',
                      style: context.textStyles.labelMedium?.copyWith(
                        color: const Color(0xFFC8D7CE),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  nextLesson.title,
                  style: context.textStyles.headlineSmall?.copyWith(
                    color: const Color(0xFFF5F3EE),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Level ${nextLesson.level} · ${nextLesson.levelTitle} · ${nextLesson.estimatedMinutes} min',
                  style: context.textStyles.bodySmall?.copyWith(
                    color: const Color(0xFFC8D7CE),
                  ),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: doneCount / total,
                    minHeight: 5,
                    backgroundColor: const Color(0x33FFFFFF),
                    valueColor: const AlwaysStoppedAnimation(Color(0xFFDFB059)),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () =>
                        context.push('/learn/lesson/${nextLesson.id}'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFF5F3EE),
                      foregroundColor: const Color(0xFF143D2C),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded, size: 19),
                    label: Text(resumeText),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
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
                        Container(
                          width: 22,
                          height: 22,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: levelDone == list.length
                                ? dna.win.withValues(alpha: 0.16)
                                : dna.surfaceMuted,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '$level',
                            style: context.textStyles.labelSmall?.copyWith(
                              color: levelDone == list.length
                                  ? dna.win
                                  : dna.inkSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            ChessCurriculum.levelTitles[level - 1],
                            style: context.textStyles.titleLarge,
                          ),
                        ),
                        Text(
                          '$levelDone/${list.length}',
                          style: context.textStyles.labelMedium?.copyWith(
                            color: dna.inkMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    DnaListGroup(
                      children: list.map((lesson) {
                        final rec = progressMap[lesson.id];
                        final completed = rec?.isCompleted == true;
                        final inProg =
                            !completed && (rec?.completedSteps ?? 0) > 0;
                        return InkWell(
                          onTap: () =>
                              context.push('/learn/lesson/${lesson.id}'),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Row(
                              children: [
                                Icon(
                                  completed
                                      ? Icons.check_circle_rounded
                                      : (inProg
                                            ? Icons.timelapse_rounded
                                            : Icons.play_circle_outline_rounded),
                                  color: completed
                                      ? dna.win
                                      : (inProg ? dna.accent : dna.primary),
                                  size: 22,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        lesson.title,
                                        style: context.textStyles.titleMedium,
                                      ),
                                      Text(
                                        '${lesson.steps.length} positions · ${lesson.estimatedMinutes} min${inProg ? ' · Step ${rec!.lastPositionIndex + 1}' : ''}',
                                        style: context.textStyles.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 18,
                                  color: dna.inkMuted,
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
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
