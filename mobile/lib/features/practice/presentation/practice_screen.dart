import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Practice'),
        actions: const [TopBarActions()],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
        children: [
          // Adaptive rating & stats strip
          DnaSurface(
            child: statsAsync.when(
              loading: () =>
                  const DnaLoadingBlock(label: 'Loading puzzle stats…'),
              error: (e, _) => DnaErrorState(message: e.toString()),
              data: (stats) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const EyebrowLabel('Tactical profile'),
                      const Spacer(),
                      DnaTag(
                        label: 'Offline ready · 806 starter',
                        color: dna.primary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: MetricValue(
                          label: 'Rating',
                          value: '${settings.puzzleRating}',
                          caption: 'Adaptive Elo',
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
                        ),
                      ),
                      Expanded(
                        child: MetricValue(
                          label: 'Due review',
                          value: '${stats.dueReviewCount}',
                          caption: 'Spaced rep.',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () =>
                          context.push('/practice/solve?mode=adaptive'),
                      icon: const Icon(Icons.play_arrow_rounded, size: 22),
                      label: const Text('Quick adaptive practice'),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),

          // Modes row
          const SectionHeader(title: 'Focused sessions'),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _ModeCard(
                  icon: Icons.wb_sunny_outlined,
                  title: 'Daily puzzle',
                  subtitle: 'Today’s pick',
                  onTap: () => context.push('/practice/solve?mode=daily'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ModeCard(
                  icon: Icons.replay_rounded,
                  title: 'Mistake review',
                  subtitle: '${statsAsync.value?.dueReviewCount ?? 0} due',
                  onTap: () => context.push('/practice/solve?mode=review'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _ModeCard(
            icon: Icons.person_search_outlined,
            title: 'Personal game puzzles',
            subtitle:
                statsAsync.value != null && statsAsync.value!.personalCount > 0
                ? '${statsAsync.value!.personalCount} saved mistake positions ready to retry'
                : 'Analyze a game and tap “Save as puzzle” on any blunder',
            onTap: () => context.push('/practice/solve?mode=personal'),
            horizontal: true,
          ),

          const SizedBox(height: 20),

          // Difficulty tiers
          const SectionHeader(title: 'By difficulty'),
          const SizedBox(height: 10),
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
                      horizontal: 10,
                      vertical: 12,
                    ),
                    onTap: () =>
                        context.push('/practice/solve?difficulty=${d.$1}'),
                    child: Column(
                      children: [
                        Text(
                          d.$2,
                          style: context.textStyles.titleMedium,
                          maxLines: 1,
                        ),
                        const SizedBox(height: 2),
                        Text(d.$3, style: context.textStyles.bodySmall),
                      ],
                    ),
                  ),
                ),
                if (d.$1 != 'advanced') const SizedBox(width: 8),
              ],
            ],
          ),

          const SizedBox(height: 20),

          // Tactical themes grid
          const SectionHeader(
            title: 'By tactical theme',
            subtitle: 'Curated & verified CC0 Lichess puzzle database',
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _featuredThemes.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.35,
            ),
            itemBuilder: (context, idx) {
              final tag = _featuredThemes[idx];
              final count = counts[tag];
              final acc = statsAsync.value?.themeAccuracy[tag];
              return DnaSurface(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                onTap: () => context.push('/practice/solve?theme=$tag'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      puzzleThemeDisplayName(tag),
                      style: context.textStyles.titleMedium?.copyWith(
                        fontSize: 13.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      acc != null
                          ? '${acc.toStringAsFixed(0)}% acc · ${count ?? '—'}'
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

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.horizontal = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool horizontal;

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    return DnaSurface(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: horizontal
          ? Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: dna.primarySoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 20, color: dna.primary),
                ),
                const SizedBox(width: 12),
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
                      Text(subtitle, style: context.textStyles.bodySmall),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.chevron_right_rounded, color: dna.inkMuted),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 22, color: dna.primary),
                const SizedBox(height: 10),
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
                ),
              ],
            ),
    );
  }
}
