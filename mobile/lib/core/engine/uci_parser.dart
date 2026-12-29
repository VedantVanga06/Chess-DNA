import 'engine_models.dart';

/// Parses raw UCI output lines from Stockfish into structured [EngineEvaluation]s.
class UciParser {
  UciParser._();

  static final _depthRe = RegExp(r'\bdepth\s+(\d+)');
  static final _scoreCpRe = RegExp(r'\bscore\s+cp\s+(-?\d+)');
  static final _scoreMateRe = RegExp(r'\bscore\s+mate\s+(-?\d+)');
  static final _nodesRe = RegExp(r'\bnodes\s+(\d+)');
  static final _pvRe = RegExp(r'\bpv\s+(.+)$');
  static final _bestMoveRe = RegExp(r'^bestmove\s+(\S+)');

  /// Parses an `info` line; returns null if the line lacks a score or depth.
  static EngineEvaluation? parseInfoLine(String line) {
    final trimmed = line.trim();
    if (!trimmed.startsWith('info ')) return null;
    if (trimmed.contains(' lowerbound ') || trimmed.contains(' upperbound ')) {
      // Ignore bound-only aspiration lines when cleaner exact lines follow.
      return null;
    }
    final depthMatch = _depthRe.firstMatch(trimmed);
    if (depthMatch == null) return null;
    final depth = int.tryParse(depthMatch.group(1)!) ?? 0;

    final mateMatch = _scoreMateRe.firstMatch(trimmed);
    final cpMatch = _scoreCpRe.firstMatch(trimmed);
    if (mateMatch == null && cpMatch == null) return null;

    final mate = mateMatch != null ? int.tryParse(mateMatch.group(1)!) : null;
    final cp = cpMatch != null ? int.tryParse(cpMatch.group(1)!) : null;
    final nodesMatch = _nodesRe.firstMatch(trimmed);
    final nodes = nodesMatch != null
        ? int.tryParse(nodesMatch.group(1)!)
        : null;

    final pvMatch = _pvRe.firstMatch(trimmed);
    final pv = pvMatch?.group(1)?.trim() ?? '';
    final bestMove =
        pv.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).firstOrNull ?? '';

    return EngineEvaluation(
      depth: depth,
      bestMoveUci: bestMove,
      pvUci: pv,
      cp: cp,
      mate: mate,
      nodes: nodes,
    );
  }

  /// Parses a `bestmove <uci>` line and returns the UCI move (or null for `(none)`).
  static String? parseBestMove(String line) {
    final m = _bestMoveRe.firstMatch(line.trim());
    if (m == null) return null;
    final move = m.group(1)!;
    if (move == '(none)' || move == '0000') return null;
    return move;
  }
}
