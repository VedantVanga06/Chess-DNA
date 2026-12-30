import 'dart:async';

import 'package:sqflite/sqflite.dart';

import '../../features/analyze/data/game_repository.dart';
import '../db/app_database.dart';
import '../device/device_battery.dart';
import '../models/domain_models.dart';
import '../network/api_client.dart';
import 'engine_models.dart';
import 'engine_service.dart';
import 'game_analysis_runner.dart';

/// Persistent entry stored in SQLite table `analysis_queue`.
class AnalysisQueueItem {
  const AnalysisQueueItem({
    required this.gameId,
    required this.mode,
    required this.priority,
    required this.status, // pending | running | paused | completed | failed
    required this.forceReanalyze,
    required this.completedPlies,
    required this.totalPlies,
    this.errorMessage,
    required this.enqueuedAt,
    required this.updatedAt,
  });

  final String gameId;
  final AnalysisMode mode;
  final int priority;
  final String status;
  final bool forceReanalyze;
  final int completedPlies;
  final int totalPlies;
  final String? errorMessage;
  final DateTime enqueuedAt;
  final DateTime updatedAt;

  factory AnalysisQueueItem.fromDbMap(Map<String, Object?> m) =>
      AnalysisQueueItem(
        gameId: m['game_id']! as String,
        mode: AnalysisMode.fromName(m['mode'] as String?),
        priority: (m['priority'] as int?) ?? 0,
        status: (m['status'] as String?) ?? 'pending',
        forceReanalyze: ((m['force_reanalyze'] as int?) ?? 0) == 1,
        completedPlies: (m['completed_plies'] as int?) ?? 0,
        totalPlies: (m['total_plies'] as int?) ?? 0,
        errorMessage: m['error_message'] as String?,
        enqueuedAt: DateTime.fromMillisecondsSinceEpoch(m['enqueued_at']! as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(m['updated_at']! as int),
      );
}

class BulkAnalysisState {
  const BulkAnalysisState({
    this.isRunning = false,
    this.isPaused = false,
    this.chargingOnly = false,
    this.batterySaver = true,
    this.waitingForCharger = false,
    this.currentGameId,
    this.currentOpponent,
    this.currentPly = 0,
    this.currentTotalPlies = 0,
    this.completedGames = 0,
    this.totalQueuedGames = 0,
    this.pendingGames = 0,
    this.failedGames = 0,
    this.estimatedRemainingSeconds,
    this.lastMessage,
    this.lastError,
  });

  final bool isRunning;
  final bool isPaused;
  final bool chargingOnly;
  final bool batterySaver;
  final bool waitingForCharger;
  final String? currentGameId;
  final String? currentOpponent;
  final int currentPly;
  final int currentTotalPlies;
  final int completedGames;
  final int totalQueuedGames;
  final int pendingGames;
  final int failedGames;
  final int? estimatedRemainingSeconds;
  final String? lastMessage;
  final String? lastError;

  bool get hasWork => pendingGames > 0 || isRunning;

  double get overallProgress {
    if (totalQueuedGames <= 0) return 0.0;
    final sub = currentTotalPlies > 0
        ? (currentPly / currentTotalPlies).clamp(0.0, 1.0)
        : 0.0;
    return ((completedGames + (isRunning ? sub : 0.0)) / totalQueuedGames)
        .clamp(0.0, 1.0);
  }

  BulkAnalysisState copyWith({
    bool? isRunning,
    bool? isPaused,
    bool? chargingOnly,
    bool? batterySaver,
    bool? waitingForCharger,
    String? currentGameId,
    String? currentOpponent,
    int? currentPly,
    int? currentTotalPlies,
    int? completedGames,
    int? totalQueuedGames,
    int? pendingGames,
    int? failedGames,
    int? estimatedRemainingSeconds,
    bool clearEta = false,
    String? lastMessage,
    String? lastError,
    bool clearError = false,
  }) => BulkAnalysisState(
    isRunning: isRunning ?? this.isRunning,
    isPaused: isPaused ?? this.isPaused,
    chargingOnly: chargingOnly ?? this.chargingOnly,
    batterySaver: batterySaver ?? this.batterySaver,
    waitingForCharger: waitingForCharger ?? this.waitingForCharger,
    currentGameId: currentGameId ?? this.currentGameId,
    currentOpponent: currentOpponent ?? this.currentOpponent,
    currentPly: currentPly ?? this.currentPly,
    currentTotalPlies: currentTotalPlies ?? this.currentTotalPlies,
    completedGames: completedGames ?? this.completedGames,
    totalQueuedGames: totalQueuedGames ?? this.totalQueuedGames,
    pendingGames: pendingGames ?? this.pendingGames,
    failedGames: failedGames ?? this.failedGames,
    estimatedRemainingSeconds: clearEta
        ? null
        : (estimatedRemainingSeconds ?? this.estimatedRemainingSeconds),
    lastMessage: lastMessage ?? this.lastMessage,
    lastError: clearError ? null : (lastError ?? this.lastError),
  );
}

/// Persistent SQLite repository backing the foreground bulk Stockfish queue.
class AnalysisQueueRepository {
  AnalysisQueueRepository(this._appDb);
  final AppDatabase _appDb;
  Database get _db => _appDb.raw;

  Future<int> enqueueGames(
    List<GameRecord> games, {
    required AnalysisMode mode,
    bool forceReanalyze = false,
    bool prioritizeLosses = true,
  }) async {
    if (games.isEmpty) return 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    var added = 0;
    await _db.transaction((txn) async {
      final alreadyAnalyzed = <String>{};
      if (!forceReanalyze) {
        final rows = await txn.rawQuery(
          'SELECT id FROM games WHERE analysis_depth IS NOT NULL AND analysis_depth > 0',
        );
        for (final r in rows) {
          alreadyAnalyzed.add(r['id']! as String);
        }
      }
      for (var i = 0; i < games.length; i++) {
        final g = games[i];
        if (!forceReanalyze && (g.isAnalyzed || alreadyAnalyzed.contains(g.id))) {
          continue;
        }
        final priority =
            (prioritizeLosses && g.result == 'loss' ? 1000 : 0) +
            (games.length - i);
        await txn.insert('analysis_queue', {
          'game_id': g.id,
          'mode': mode.name,
          'priority': priority,
          'status': 'pending',
          'force_reanalyze': forceReanalyze ? 1 : 0,
          'completed_plies': 0,
          'total_plies': g.plyCount,
          'error_message': null,
          'enqueued_at': now,
          'updated_at': now,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        added += 1;
      }
    });
    return added;
  }

  /// Recovers any rows stranded in `running` status after an OS kill/restart.
  Future<void> recoverInterrupted() async {
    await _db.update(
      'analysis_queue',
      {'status': 'pending', 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: "status = 'running'",
    );
  }

  Future<List<AnalysisQueueItem>> listQueue() async {
    final rows = await _db.query(
      'analysis_queue',
      orderBy: 'priority DESC, enqueued_at ASC',
    );
    return rows.map(AnalysisQueueItem.fromDbMap).toList(growable: false);
  }

  Future<AnalysisQueueItem?> nextPending() async {
    final rows = await _db.query(
      'analysis_queue',
      where: "status IN ('pending', 'paused')",
      orderBy: 'priority DESC, enqueued_at ASC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return AnalysisQueueItem.fromDbMap(rows.first);
  }

  Future<void> updateStatus(
    String gameId,
    String status, {
    int? completedPlies,
    int? totalPlies,
    String? errorMessage,
  }) async {
    final map = <String, Object?>{
      'status': status,
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    };
    if (completedPlies != null) map['completed_plies'] = completedPlies;
    if (totalPlies != null) map['total_plies'] = totalPlies;
    if (errorMessage != null || status == 'completed' || status == 'pending') {
      map['error_message'] = errorMessage;
    }
    await _db.update(
      'analysis_queue',
      map,
      where: 'game_id = ?',
      whereArgs: [gameId],
    );
  }

  Future<void> clearCompletedAndFailed() async {
    await _db.delete(
      'analysis_queue',
      where: "status IN ('completed', 'failed')",
    );
  }

  Future<void> clearAll() async {
    await _db.delete('analysis_queue');
  }

  Future<({int total, int completed, int pending, int failed})> counts() async {
    final rows = await _db.rawQuery(
      'SELECT status, COUNT(*) AS c FROM analysis_queue GROUP BY status',
    );
    var total = 0, completed = 0, pending = 0, failed = 0;
    for (final r in rows) {
      final st = r['status'] as String?;
      final c = (r['c'] as int?) ?? 0;
      total += c;
      if (st == 'completed') {
        completed += c;
      } else if (st == 'failed') {
        failed += c;
      } else {
        pending += c;
      }
    }
    return (total: total, completed: completed, pending: pending, failed: failed);
  }
}

/// Runs queued games sequentially through a single [EngineService] instance.
///
/// Honest Android lifecycle design: runs strictly in foreground (no fake
/// background service claims), checkpoints every game to SQLite, supports
/// pause/resume/cancel, checks real [DeviceBattery.isCharging] when
/// charging-only mode is enabled, and recovers cleanly after app restarts.
class BulkAnalysisCoordinator {
  BulkAnalysisCoordinator({
    required this.queueRepo,
    required this.gameRepo,
    required this.engine,
    required this.onStateChanged,
    required this.onGameCompleted,
    Future<bool?> Function()? chargingCheck,
  }) : _chargingCheck = chargingCheck ?? DeviceBattery.isCharging;

  final AnalysisQueueRepository queueRepo;
  final GameRepository gameRepo;
  final EngineService engine;
  final void Function(BulkAnalysisState state) onStateChanged;
  final Future<void> Function(GameAnalysisResult result) onGameCompleted;
  final Future<bool?> Function() _chargingCheck;

  BulkAnalysisState _state = const BulkAnalysisState();
  BulkAnalysisState get state => _state;
  CancelToken? _activeToken;
  bool _loopActive = false;
  bool _pauseRequested = false;

  void _emit(BulkAnalysisState next) {
    _state = next;
    onStateChanged(next);
  }

  Future<void> refreshFromDb() async {
    await queueRepo.recoverInterrupted();
    final c = await queueRepo.counts();
    _emit(
      _state.copyWith(
        totalQueuedGames: c.total,
        completedGames: c.completed,
        pendingGames: c.pending,
        failedGames: c.failed,
      ),
    );
  }

  void setChargingOnly(bool value) {
    _emit(_state.copyWith(chargingOnly: value, waitingForCharger: false));
  }

  void setBatterySaver(bool value) {
    _emit(_state.copyWith(batterySaver: value));
  }

  Future<int> enqueueAndStart(
    List<GameRecord> games, {
    required AnalysisMode mode,
    bool forceReanalyze = false,
    bool prioritizeLosses = true,
  }) async {
    await queueRepo.clearCompletedAndFailed();
    final added = await queueRepo.enqueueGames(
      games,
      mode: mode,
      forceReanalyze: forceReanalyze,
      prioritizeLosses: prioritizeLosses,
    );
    await refreshFromDb();
    if (added > 0) {
      unawaited(startOrResume());
    }
    return added;
  }

  Future<void> startOrResume() async {
    if (_loopActive) return;
    _pauseRequested = false;
    _loopActive = true;
    await queueRepo.recoverInterrupted();
    final initialCounts = await queueRepo.counts();
    if (initialCounts.pending == 0) {
      _loopActive = false;
      _emit(
        _state.copyWith(
          isRunning: false,
          isPaused: false,
          totalQueuedGames: initialCounts.total,
          completedGames: initialCounts.completed,
          pendingGames: 0,
          failedGames: initialCounts.failed,
        ),
      );
      return;
    }

    if (_state.chargingOnly) {
      final charging = await _chargingCheck();
      if (charging == false) {
        _loopActive = false;
        _emit(
          _state.copyWith(
            isRunning: false,
            isPaused: true,
            waitingForCharger: true,
            lastMessage: 'Paused — waiting for device charger.',
          ),
        );
        return;
      }
    }

    _emit(
      _state.copyWith(
        isRunning: true,
        isPaused: false,
        waitingForCharger: false,
        clearError: true,
        totalQueuedGames: initialCounts.total,
        completedGames: initialCounts.completed,
        pendingGames: initialCounts.pending,
        failedGames: initialCounts.failed,
      ),
    );

    final runner = GameAnalysisRunner(engine);
    final runWatch = Stopwatch()..start();
    var measuredPlies = 0;

    try {
      while (!_pauseRequested) {
        if (_state.chargingOnly) {
          final charging = await _chargingCheck();
          if (charging == false) {
            _pauseRequested = true;
            _emit(
              _state.copyWith(
                waitingForCharger: true,
                lastMessage: 'Paused — unplugged while charging-only is enabled.',
              ),
            );
            break;
          }
        }

        final item = await queueRepo.nextPending();
        if (item == null) break;

        final game = await gameRepo.getGameById(item.gameId);
        if (game == null || (game.pgn ?? '').trim().isEmpty) {
          await queueRepo.updateStatus(
            item.gameId,
            'failed',
            errorMessage: 'Game PGN missing.',
          );
          continue;
        }
        if (!item.forceReanalyze && game.isAnalyzed) {
          await queueRepo.updateStatus(item.gameId, 'completed');
          continue;
        }

        final config = EngineConfig.forMode(
          item.mode,
          batterySaver: _state.batterySaver,
        );
        await engine.configure(config);
        await queueRepo.updateStatus(item.gameId, 'running');

        final token = CancelToken();
        _activeToken = token;
        final countsNow = await queueRepo.counts();
        _emit(
          _state.copyWith(
            currentGameId: game.id,
            currentOpponent: game.opponentName,
            currentPly: 0,
            currentTotalPlies: game.plyCount,
            completedGames: countsNow.completed,
            pendingGames: countsNow.pending,
            totalQueuedGames: countsNow.total,
            failedGames: countsNow.failed,
            lastMessage: 'Analyzing vs ${game.opponentName} (${item.mode.label})…',
          ),
        );

        try {
          final result = await runner.analyzeGame(
            gameId: game.id,
            pgn: game.pgn ?? '',
            mode: item.mode,
            cancelToken: token,
            onProgress: (done, total, _) {
              measuredPlies += 1;
              int? etaSec;
              if (measuredPlies >= 4 && runWatch.elapsedMilliseconds > 200) {
                final msPerPly = runWatch.elapsedMilliseconds / measuredPlies;
                final remainingGamesAfter = (countsNow.pending - 1).clamp(0, 500);
                final estPliesLeft =
                    (total - done).clamp(0, 300) + remainingGamesAfter * 55;
                etaSec = ((estPliesLeft * msPerPly) / 1000.0).round();
              }
              _emit(
                _state.copyWith(
                  currentPly: done,
                  currentTotalPlies: total,
                  estimatedRemainingSeconds: etaSec,
                ),
              );
              if (done % 6 == 0 || done == total) {
                unawaited(
                  queueRepo.updateStatus(
                    game.id,
                    'running',
                    completedPlies: done,
                    totalPlies: total,
                  ),
                );
              }
            },
          );

          await gameRepo.saveGameAnalysis(
            result,
            playerColor: game.playerColor,
          );
          await queueRepo.updateStatus(
            game.id,
            'completed',
            completedPlies: result.plies.length,
            totalPlies: result.plies.length,
          );
          await onGameCompleted(result);

          final updatedCounts = await queueRepo.counts();
          _emit(
            _state.copyWith(
              completedGames: updatedCounts.completed,
              pendingGames: updatedCounts.pending,
              failedGames: updatedCounts.failed,
              totalQueuedGames: updatedCounts.total,
            ),
          );

          // Brief thermal cool-down between games for mid-range phones.
          if (!_pauseRequested &&
              updatedCounts.pending > 0 &&
              config.coolDownBetweenGamesMs > 0) {
            await Future<void>.delayed(
              Duration(milliseconds: config.coolDownBetweenGamesMs),
            );
          }
        } on AppException catch (e) {
          if (e.code == 'cancelled') {
            await queueRepo.updateStatus(item.gameId, 'paused');
            break;
          }
          if (e.code == 'engine_assets_missing') {
            await queueRepo.updateStatus(item.gameId, 'pending');
            _pauseRequested = true;
            _emit(_state.copyWith(lastError: e.message));
            break;
          }
          await queueRepo.updateStatus(
            item.gameId,
            'failed',
            errorMessage: e.message,
          );
          _emit(_state.copyWith(lastError: e.message));
        } catch (e) {
          await queueRepo.updateStatus(
            item.gameId,
            'failed',
            errorMessage: e.toString(),
          );
          _emit(_state.copyWith(lastError: e.toString()));
        } finally {
          _activeToken = null;
        }
      }
    } finally {
      _loopActive = false;
      final finalCounts = await queueRepo.counts();
      _emit(
        _state.copyWith(
          isRunning: false,
          isPaused: _pauseRequested && finalCounts.pending > 0,
          completedGames: finalCounts.completed,
          pendingGames: finalCounts.pending,
          failedGames: finalCounts.failed,
          totalQueuedGames: finalCounts.total,
          clearEta: true,
          lastMessage: finalCounts.pending == 0
              ? 'Queue finished (${finalCounts.completed} analyzed).'
              : (_state.waitingForCharger
                    ? 'Paused — waiting for device charger.'
                    : 'Queue paused (${finalCounts.pending} remaining).'),
        ),
      );
    }
  }

  void pause() {
    _pauseRequested = true;
    _activeToken?.cancel();
  }

  Future<void> cancelAndClear() async {
    _pauseRequested = true;
    _activeToken?.cancel();
    await queueRepo.clearAll();
    _emit(
      BulkAnalysisState(
        chargingOnly: _state.chargingOnly,
        batterySaver: _state.batterySaver,
        lastMessage: 'Analysis queue cleared.',
      ),
    );
  }
}
