import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/state/app_providers.dart';
import '../../../core/theme/chess_dna_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common_widgets.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dna = context.dna;
    final profilesAsync = ref.watch(profilesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Connected accounts'),
        actions: [
          IconButton(
            tooltip: 'Add profile',
            icon: Icon(Icons.add_rounded, color: dna.primary),
            onPressed: () => context.push('/analyze/import'),
          ),
        ],
      ),
      body: profilesAsync.when(
        loading: () => const DnaLoadingBlock(),
        error: (e, _) => Padding(
          padding: const EdgeInsets.all(16),
          child: DnaErrorState(message: e.toString()),
        ),
        data: (profiles) {
          if (profiles.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: DnaEmptyState(
                  icon: Icons.person_outline_rounded,
                  title: 'No connected accounts yet',
                  message: 'Link public Chess.com or Lichess usernames to sync your games incrementally.',
                  actionLabel: 'Import games',
                  onAction: () => context.push('/analyze/import'),
                ),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ...profiles.map(
                (p) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: DnaSurface(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: dna.primarySoft,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(Icons.person_rounded, color: dna.primary),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.displayName,
                                style: context.textStyles.titleMedium,
                              ),
                              Text(
                                '${p.platformLabel}${p.latestRating != null ? ' · ${p.latestRating}' : ''}${p.lastSyncedAt != null ? ' · Synced ${Formatters.relativeTime(p.lastSyncedAt!)}' : ''}',
                                style: context.textStyles.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Remove profile and its games',
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            color: dna.loss,
                          ),
                          onPressed: () async {
                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Remove profile?'),
                                content: Text(
                                  'This deletes ${p.displayName} and all locally imported games associated with it.',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(false),
                                    child: const Text('Cancel'),
                                  ),
                                  FilledButton(
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(true),
                                    child: const Text('Remove'),
                                  ),
                                ],
                              ),
                            );
                            if (confirmed == true) {
                              await ref
                                  .read(gameRepositoryProvider)
                                  .deleteProfile(p.id);
                              ref.read(dataVersionProvider.notifier).bump();
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => context.push('/analyze/import'),
                  icon: const Icon(Icons.sync_rounded),
                  label: const Text('Sync or add account'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
