import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/state/app_providers.dart';
import '../../core/theme/brand_mark.dart';
import '../../core/theme/chess_dna_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../coach/domain/coach_engine.dart';

/// Frictionless first-run setup: zero account creation required, skippable anytime.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _nameCtrl = TextEditingController();
  int _dailyMinutes = 15;
  CoachGoal _goal = CoachGoal.balanced;
  bool _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _finish({bool importAfter = false}) async {
    if (_saving) return;
    setState(() => _saving = true);
    await ref
        .read(settingsProvider.notifier)
        .patch(
          (s) => s.copyWith(
            onboardingCompleted: true,
            playerDisplayName: _nameCtrl.text.trim(),
            dailyMinutes: _dailyMinutes,
            coachGoal: _goal,
          ),
        );
    if (!mounted) return;
    context.go('/today');
    if (importAfter) {
      await context.push('/analyze/import');
    }
  }

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    return Scaffold(
      backgroundColor: dna.canvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 28),
          children: [
            Row(
              children: [
                const ChessDnaBrandMark(size: 40),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Chess DNA',
                      style: ChessDnaTheme.editorial(
                        fontSize: 21,
                        color: dna.ink,
                      ),
                    ),
                    Text(
                      'Know your game. Master your game.',
                      style: context.textStyles.bodySmall,
                    ),
                  ],
                ),
                const Spacer(),
                TextButton(
                  onPressed: _saving ? null : () => _finish(),
                  child: const Text('Skip'),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Text(
              'Evidence-based chess improvement, built for your games.',
              style: context.textStyles.displaySmall,
            ),
            const SizedBox(height: 10),
            Text(
              'Local Stockfish analysis, 3,600 offline tactical puzzles, interactive lessons, and honest coaching — private by design, no account or subscription required.',
              style: context.textStyles.bodyLarge?.copyWith(
                color: dna.inkSecondary,
              ),
            ),
            const SizedBox(height: 24),
            DnaSurface(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const EyebrowLabel('Personalize your study'),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _nameCtrl,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: 'First name or handle (optional)',
                      hintText: 'Shown in your daily greeting',
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Daily training budget',
                    style: context.textStyles.titleSmall,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [5, 10, 15, 20, 30].map((m) {
                      final selected = _dailyMinutes == m;
                      return ChoiceChip(
                        label: Text('$m min'),
                        selected: selected,
                        onSelected: (_) => setState(() => _dailyMinutes = m),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 18),
                  Text('Primary focus', style: context.textStyles.titleSmall),
                  const SizedBox(height: 8),
                  ...CoachGoal.values.map((g) {
                    final selected = _goal == g;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: InkWell(
                        onTap: () => setState(() => _goal = g),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: selected ? dna.primarySoft : dna.canvas,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: selected ? dna.primary : dna.border,
                              width: selected ? 1.4 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      g.label,
                                      style: context.textStyles.titleMedium
                                          ?.copyWith(
                                            color: selected
                                                ? dna.primary
                                                : dna.ink,
                                          ),
                                    ),
                                    Text(
                                      g.description,
                                      style: context.textStyles.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                selected
                                    ? Icons.check_circle_rounded
                                    : Icons.circle_outlined,
                                color: selected ? dna.primary : dna.inkMuted,
                                size: 20,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _saving ? null : () => _finish(),
                child: const Text('Start training'),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _saving ? null : () => _finish(importAfter: true),
                icon: const Icon(Icons.download_rounded, size: 19),
                label: const Text('Connect Chess.com or Lichess games'),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Public usernames only. We never ask for passwords or send your game history to any Chess DNA server.',
              textAlign: TextAlign.center,
              style: context.textStyles.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
