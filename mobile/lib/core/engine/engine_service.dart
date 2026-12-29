import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:stockfish/stockfish.dart';

import '../network/api_client.dart';
import 'engine_models.dart';
import 'uci_parser.dart';

/// Abstraction over a local UCI chess engine so tests can inject deterministic fakes.
abstract class EngineService {
  bool get isAvailable;
  String get engineName;

  Future<void> initialize();

  /// Evaluates [fen] from the **side-to-move** perspective up to [depth] or [moveTimeCapMs].
  Future<EngineEvaluation> evaluatePosition(
    String fen, {
    required int depth,
    int moveTimeCapMs = 600,
    CancelToken? cancelToken,
  });

  Future<void> dispose();
}

/// Real Stockfish 18 integration using Dart FFI via `package:stockfish`.
///
/// Enforces single-instance lifecycle, serializes position queries, supports
/// cooperative cancellation via `stop`, and degrades gracefully on platforms
/// where native Stockfish binaries are unavailable (such as headless tests).
class StockfishEngineService implements EngineService {
  Stockfish? _stockfish;
  StreamSubscription<String>? _sub;
  final List<void Function(String line)> _listeners = [];
  bool _initialized = false;
  bool _failed = false;
  Future<void> _serialChain = Future<void>.value();

  @override
  bool get isAvailable => !_failed && !kIsWeb;

  @override
  String get engineName => 'Stockfish 18 (local)';

  @override
  Future<void> initialize() async {
    if (_initialized || _failed || kIsWeb) return;
    try {
      final instance = Stockfish();
      _stockfish = instance;
      _sub = instance.stdout.listen((line) {
        for (final listener in List.of(_listeners)) {
          listener(line);
        }
      });

      final ready = await _waitForState(
        instance,
        timeout: const Duration(seconds: 12),
      );
      if (!ready) {
        _failed = true;
        throw const AppException(
          'Local Stockfish engine did not become ready in time.',
          code: 'engine_timeout',
        );
      }

      instance.stdin = 'uci';
      await _waitForLine('uciok', timeout: const Duration(seconds: 5));
      // Conservative mobile defaults to avoid overheating and memory pressure
      instance.stdin = 'setoption name Threads value 1';
      instance.stdin = 'setoption name Hash value 16';
      instance.stdin = 'isready';
      await _waitForLine('readyok', timeout: const Duration(seconds: 5));
      _initialized = true;
    } catch (e) {
      _failed = true;
      await dispose();
      if (e is AppException) rethrow;
      throw AppException(
        'Local Stockfish engine is unavailable on this device or platform.',
        code: 'engine_unavailable',
        cause: e,
      );
    }
  }

  Future<bool> _waitForState(
    Stockfish instance, {
    required Duration timeout,
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      if (instance.state.value == StockfishState.ready) return true;
      if (instance.state.value == StockfishState.error ||
          instance.state.value == StockfishState.disposed) {
        return false;
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    return instance.state.value == StockfishState.ready;
  }

  Future<void> _waitForLine(String token, {required Duration timeout}) {
    final completer = Completer<void>();
    late void Function(String) listener;
    Timer? timer;
    listener = (line) {
      if (line.trim().startsWith(token) && !completer.isCompleted) {
        timer?.cancel();
        _listeners.remove(listener);
        completer.complete();
      }
    };
    _listeners.add(listener);
    timer = Timer(timeout, () {
      _listeners.remove(listener);
      if (!completer.isCompleted) {
        completer.completeError(
          AppException(
            'Stockfish timed out waiting for $token.',
            code: 'engine_timeout',
          ),
        );
      }
    });
    return completer.future;
  }

  @override
  Future<EngineEvaluation> evaluatePosition(
    String fen, {
    required int depth,
    int moveTimeCapMs = 600,
    CancelToken? cancelToken,
  }) {
    final completer = Completer<EngineEvaluation>();
    _serialChain = _serialChain.then((_) async {
      try {
        if (cancelToken?.isCancelled ?? false) {
          completer.completeError(
            const AppException('Analysis cancelled.', code: 'cancelled'),
          );
          return;
        }
        if (!_initialized) {
          await initialize();
        }
        final instance = _stockfish;
        if (instance == null) {
          completer.completeError(
            const AppException(
              'Stockfish engine not initialized.',
              code: 'engine_unavailable',
            ),
          );
          return;
        }
        final eval = await _runGoCommand(
          instance,
          fen,
          depth: depth,
          moveTimeCapMs: moveTimeCapMs,
          cancelToken: cancelToken,
        );
        completer.complete(eval);
      } catch (e) {
        completer.completeError(e);
      }
    });
    return completer.future;
  }

  Future<EngineEvaluation> _runGoCommand(
    Stockfish instance,
    String fen, {
    required int depth,
    required int moveTimeCapMs,
    CancelToken? cancelToken,
  }) async {
    final completer = Completer<EngineEvaluation>();
    EngineEvaluation? latest;
    Timer? pollCancel;
    Timer? timeout;

    late void Function(String) listener;
    void cleanup() {
      pollCancel?.cancel();
      timeout?.cancel();
      _listeners.remove(listener);
    }

    listener = (line) {
      final info = UciParser.parseInfoLine(line);
      if (info != null && (latest == null || info.depth >= latest!.depth)) {
        latest = info;
      }
      final best = UciParser.parseBestMove(line);
      if (best != null || line.trim().startsWith('bestmove ')) {
        cleanup();
        if (!completer.isCompleted) {
          if (cancelToken?.isCancelled ?? false) {
            completer.completeError(
              const AppException('Analysis cancelled.', code: 'cancelled'),
            );
          } else {
            final chosen = best ?? latest?.bestMoveUci ?? '';
            completer.complete(
              EngineEvaluation(
                depth: latest?.depth ?? 0,
                bestMoveUci: chosen,
                pvUci: latest?.pvUci.isNotEmpty == true
                    ? latest!.pvUci
                    : chosen,
                cp: latest?.cp,
                mate: latest?.mate,
                nodes: latest?.nodes,
              ),
            );
          }
        }
      }
    };

    _listeners.add(listener);
    instance.stdin = 'position fen $fen';
    instance.stdin = 'go depth $depth movetime $moveTimeCapMs';

    pollCancel = Timer.periodic(const Duration(milliseconds: 120), (_) {
      if (cancelToken?.isCancelled ?? false) {
        instance.stdin = 'stop';
        pollCancel?.cancel();
      }
    });

    timeout = Timer(Duration(milliseconds: moveTimeCapMs + 4000), () {
      instance.stdin = 'stop';
      if (!completer.isCompleted) {
        cleanup();
        completer.complete(
          latest ??
              const EngineEvaluation(
                depth: 0,
                bestMoveUci: '',
                pvUci: '',
                cp: 0,
              ),
        );
      }
    });

    return completer.future;
  }

  @override
  Future<void> dispose() async {
    _listeners.clear();
    await _sub?.cancel();
    _sub = null;
    try {
      final instance = _stockfish;
      _stockfish = null;
      _initialized = false;
      if (instance != null && instance.state.value != StockfishState.disposed) {
        instance.stdin = 'quit';
        instance.dispose();
      }
    } catch (_) {
      // Ignore shutdown races on native engine disposal.
    }
  }
}
