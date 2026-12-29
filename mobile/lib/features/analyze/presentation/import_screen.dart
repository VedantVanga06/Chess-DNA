import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/chess_dna_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../data/game_import_service.dart';

/// Multi-source import hub supporting Chess.com, Lichess, PGN/JSON/NDJSON archives,
/// incremental sync, configurable limits, cancellation, and a clearly labeled demo set.
class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({super.key});

  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  final _usernameCtrl = TextEditingController();
  String _platform = 'chesscom';
  int _maxGames = 300;
  RatedFilter _ratedFilter = RatedFilter.all;
  bool _incrementalSync = true;
  bool _busy = false;
  String? _statusMsg;
  String? _errorMsg;
  CancelToken? _cancelToken;

  @override
  void dispose() {
    _cancelToken?.cancel();
    _usernameCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchPublic() async {
    final err = GameImportService.validateUsername(_usernameCtrl.text);
    if (err != null) {
      setState(() => _errorMsg = err);
      return;
    }
    final cancel = CancelToken();
    setState(() {
      _busy = true;
      _errorMsg = null;
      _statusMsg = 'Connecting…';
      _cancelToken = cancel;
    });

    try {
      final repo = ref.read(gameRepositoryProvider);
      final importer = ref.read(gameImportServiceProvider);
      final username = _usernameCtrl.text.trim();
      final profile = await repo.upsertProfile(
        platform: _platform,
        username: username,
        displayName: username,
      );
      final options = ImportOptions(
        maxGames: _maxGames,
        ratedFilter: _ratedFilter,
      );

      final result = _platform == 'chesscom'
          ? await importer.fetchChessCom(
              username: username,
              profileId: profile.id,
              options: options,
              alreadySyncedMonths: _incrementalSync
                  ? await repo.getCompletedSyncMonths(profile.id)
                  : const {},
              cancelToken: cancel,
              onProgress: (msg, _) {
                if (mounted) setState(() => _statusMsg = msg);
              },
            )
          : await importer.fetchLichess(
              username: username,
              profileId: profile.id,
              options: options,
              cancelToken: cancel,
              onProgress: (msg, _) {
                if (mounted) setState(() => _statusMsg = msg);
              },
            );

      final inserted = await repo.insertGames(result.games);
      await repo.markSyncMonths(profile.id, result.completedArchiveKeys);
      await repo.upsertProfile(
        platform: _platform,
        username: username,
        latestRating: result.latestRating,
        lastSyncedAt: DateTime.now(),
      );
      await ref
          .read(progressRepositoryProvider)
          .logActivity(
            activityType: 'import',
            referenceId: _platform,
            durationSeconds: 30,
          );
      await syncAchievements(ref);

      if (!mounted) return;
      final msg = inserted > 0
          ? 'Imported $inserted new games (${result.games.length - inserted} duplicates skipped).'
          : 'Up to date — ${result.games.length} checked, no new games found.';
      setState(() {
        _statusMsg = msg;
        _busy = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      if (inserted > 0) context.pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMsg = e.toString();
        _busy = false;
        _statusMsg = null;
      });
    } finally {
      _cancelToken = null;
    }
  }

  Future<void> _importLocalFile() async {
    setState(() {
      _errorMsg = null;
      _statusMsg = null;
    });
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pgn', 'json', 'ndjson', 'jsonl', 'txt'],
      );
      if (picked.isEmpty) return;
      final file = picked.first;
      final path = file.path;
      if (path == null) {
        setState(() => _errorMsg = 'Could not access the selected file path.');
        return;
      }
      final ioFile = File(path);
      if (await ioFile.length() > 25 * 1024 * 1024) {
        setState(() => _errorMsg = 'File exceeds the 25 MB safety limit.');
        return;
      }
      setState(() {
        _busy = true;
        _statusMsg = 'Reading ${file.name}…';
      });
      final content = await ioFile.readAsString();
      final importer = ref.read(gameImportServiceProvider);
      final repo = ref.read(gameRepositoryProvider);
      final lower = file.name.toLowerCase();
      final handle = _usernameCtrl.text.trim();

      final profile = await repo.upsertProfile(
        platform: 'local',
        username: handle.isNotEmpty ? handle : 'imported',
        displayName: handle.isNotEmpty ? handle : 'Local Import',
      );

      final result = lower.endsWith('.pgn')
          ? importer.importPgnText(
              pgnText: content,
              username: handle,
              profileId: profile.id,
            )
          : importer.normalizeRawGames(
              importer.parseArchiveText(content),
              username: handle.isNotEmpty ? handle : 'player',
              platform: 'pgn',
              profileId: profile.id,
              options: ImportOptions(maxGames: _maxGames),
            );

      final inserted = await repo.insertGames(result.games);
      await syncAchievements(ref);
      if (!mounted) return;
      final msg = 'Imported $inserted game(s) from ${file.name}.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      setState(() {
        _busy = false;
        _statusMsg = msg;
      });
      if (inserted > 0) context.pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _errorMsg = e.toString();
      });
    }
  }

  Future<void> _loadDemo() async {
    setState(() {
      _busy = true;
      _errorMsg = null;
      _statusMsg = 'Loading fictional demo games…';
    });
    final repo = ref.read(gameRepositoryProvider);
    final profile = await repo.upsertProfile(
      platform: 'demo',
      username: 'demo-player',
      displayName: 'Fictional Demo',
    );
    final batch = ref
        .read(gameImportServiceProvider)
        .buildFictionalDemoGames(profileId: profile.id);
    final inserted = await repo.insertGames(batch.games);
    await repo.upsertProfile(
      platform: 'demo',
      username: 'demo-player',
      displayName: 'Fictional Demo',
      latestRating: batch.latestRating,
      lastSyncedAt: DateTime.now(),
    );
    ref.read(dataVersionProvider.notifier).bump();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          inserted > 0
              ? 'Loaded $inserted fictional demo games (delete anytime in Settings).'
              : 'Fictional demo games are already loaded.',
        ),
      ),
    );
    setState(() => _busy = false);
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final dna = context.dna;
    return Scaffold(
      appBar: AppBar(title: const Text('Import games')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          DnaSurface(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const EyebrowLabel('Public player sync'),
                const SizedBox(height: 6),
                Text(
                  'Fetch standard completed games directly from Chess.com or Lichess. No password or login token is ever needed.',
                  style: context.textStyles.bodyMedium,
                ),
                const SizedBox(height: 16),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'chesscom', label: Text('Chess.com')),
                    ButtonSegment(value: 'lichess', label: Text('Lichess')),
                  ],
                  selected: {_platform},
                  onSelectionChanged: _busy
                      ? null
                      : (v) => setState(() => _platform = v.first),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _usernameCtrl,
                  enabled: !_busy,
                  autocorrect: false,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _fetchPublic(),
                  decoration: InputDecoration(
                    labelText: _platform == 'chesscom'
                        ? 'Chess.com username'
                        : 'Lichess username',
                    hintText: _platform == 'chesscom'
                        ? 'e.g. hikaru or your handle'
                        : 'e.g. thibault or your handle',
                    prefixIcon: const Icon(Icons.person_outline_rounded),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Maximum games per sync',
                  style: context.textStyles.titleSmall,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [150, 300, 600, 1000].map((n) {
                    return ChoiceChip(
                      label: Text('$n'),
                      selected: _maxGames == n,
                      onSelected: _busy
                          ? null
                          : (_) => setState(() => _maxGames = n),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                Text('Game filter', style: context.textStyles.titleSmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: RatedFilter.values.map((f) {
                    return ChoiceChip(
                      label: Text(f.label),
                      selected: _ratedFilter == f,
                      onSelected: _busy
                          ? null
                          : (_) => setState(() => _ratedFilter = f),
                    );
                  }).toList(),
                ),
                if (_platform == 'chesscom') ...[
                  const SizedBox(height: 8),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: _incrementalSync,
                    onChanged: _busy
                        ? null
                        : (v) => setState(() => _incrementalSync = v),
                    title: Text(
                      'Incremental sync',
                      style: context.textStyles.titleMedium,
                    ),
                    subtitle: Text(
                      'Skip already-downloaded past months to stay fast and respectful of API limits.',
                      style: context.textStyles.bodySmall,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                if (_busy) ...[
                  Row(
                    children: [
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _statusMsg ?? 'Working…',
                          style: context.textStyles.bodyMedium,
                        ),
                      ),
                      TextButton(
                        onPressed: () => _cancelToken?.cancel(),
                        child: const Text('Cancel'),
                      ),
                    ],
                  ),
                ] else ...[
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _fetchPublic,
                      icon: const Icon(Icons.sync_rounded, size: 19),
                      label: const Text('Fetch public games'),
                    ),
                  ),
                ],
                if (_errorMsg != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: dna.loss.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: dna.loss.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.error_outline_rounded,
                          size: 18,
                          color: dna.loss,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _errorMsg!,
                            style: context.textStyles.bodySmall?.copyWith(
                              color: dna.loss,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          DnaSurface(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const EyebrowLabel('Offline archive import'),
                const SizedBox(height: 6),
                Text(
                  'Load local PGN files, Chess.com JSON archives, or Lichess NDJSON exports (up to 25 MB). Enter your username above to orient PGN games accurately.',
                  style: context.textStyles.bodyMedium,
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _importLocalFile,
                    icon: const Icon(Icons.upload_file_rounded, size: 19),
                    label: const Text('Choose PGN, JSON, or NDJSON file'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          DnaSurface(
            padding: const EdgeInsets.all(18),
            color: dna.surfaceMuted,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const EyebrowLabel('Preview without an account'),
                const SizedBox(height: 6),
                Text(
                  'Explore charts, opening intelligence, and interactive game review with 24 clearly labeled fictional sample games.',
                  style: context.textStyles.bodyMedium,
                ),
                const SizedBox(height: 12),
                TextButton.icon(
                  onPressed: _busy ? null : _loadDemo,
                  icon: const Icon(Icons.science_outlined, size: 18),
                  label: const Text('Load fictional demo set'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
