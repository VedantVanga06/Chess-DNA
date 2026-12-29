import 'package:dartchess/dartchess.dart';

/// Game phase classification based on material and move number.
enum GamePhase {
  opening('Opening'),
  middlegame('Middlegame'),
  endgame('Endgame');

  const GamePhase(this.label);
  final String label;
}

/// Parsed mainline move with metadata for replay, analysis, and opening lookup.
class ParsedMove {
  const ParsedMove({
    required this.ply,
    required this.san,
    required this.uci,
    required this.fenBefore,
    required this.fenAfter,
    required this.side,
    required this.move,
    this.clockSeconds,
    this.comment,
  });

  final int ply;
  final String san;
  final String uci;
  final String fenBefore;
  final String fenAfter;
  final Side side;
  final Move move;
  final double? clockSeconds;
  final String? comment;
}

/// Parses a FEN string safely into a [Chess] position, returning null if invalid.
Chess? tryParseFen(String fen) {
  try {
    final setup = Setup.parseFen(fen.trim());
    return Chess.fromSetup(setup);
  } catch (_) {
    return null;
  }
}

/// Validates and parses a PGN mainline into [ParsedMove] entries with clocks.
///
/// Uses `dartchess`'s strict legal move validation; returns an empty list if
/// the PGN contains no valid moves or is malformed.
List<ParsedMove> parsePgnMainline(String pgn) {
  if (pgn.trim().isEmpty) return const [];
  try {
    final game = PgnGame.parsePgn(pgn);
    return extractMainlineMoves(game);
  } catch (_) {
    return _fallbackParseMoveText(pgn);
  }
}

List<ParsedMove> extractMainlineMoves(PgnGame<PgnNodeData> game) {
  Position pos = PgnGame.startingPosition(game.headers);
  if (pos is! Chess) return const [];
  final moves = <ParsedMove>[];
  var ply = 0;

  for (final node in game.moves.mainline()) {
    final san = node.san;
    final parsed = pos.parseSan(san);
    if (parsed == null) break;
    ply += 1;
    final fenBefore = pos.fen;
    final side = pos.turn;
    final nextPos = pos.play(parsed);
    final clock = _extractClock(node.comments);
    moves.add(
      ParsedMove(
        ply: ply,
        san: san,
        uci: parsed.uci,
        fenBefore: fenBefore,
        fenAfter: nextPos.fen,
        side: side,
        move: parsed,
        clockSeconds: clock,
        comment: node.comments?.join(' '),
      ),
    );
    pos = nextPos;
  }
  return moves;
}

/// Extracts PGN headers cleanly (supports `dartchess` parser with safe fallback).
Map<String, String> parsePgnHeaders(String pgn) {
  try {
    final game = PgnGame.parsePgn(pgn);
    return Map<String, String>.from(game.headers);
  } catch (_) {
    final map = <String, String>{};
    final re = RegExp(r'^\[(\w+)\s+"([^"\r\n]*)"\]', multiLine: true);
    for (final m in re.allMatches(pgn)) {
      map[m.group(1)!] = m.group(2)!;
    }
    return map;
  }
}

/// Splits a multi-game PGN file safely into individual PGN chunks.
List<String> splitMultiPgn(String rawText) {
  final normalized = rawText.replaceAll('\r\n', '\n').trim();
  if (normalized.isEmpty) return const [];
  final parts = normalized.split(RegExp(r'\n+\s*(?=\[Event\s+")'));
  return parts
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList(growable: false);
}

List<ParsedMove> _fallbackParseMoveText(String rawMoves) {
  final stripped = rawMoves
      .replaceAll(RegExp(r'\[[^\]]*\]'), ' ')
      .replaceAll(RegExp(r'\{[^}]*\}'), ' ')
      .replaceAll(RegExp(r'\([^)]*\)'), ' ')
      .replaceAll(RegExp(r'\d+\.+'), ' ')
      .replaceAll(RegExp(r'(1-0|0-1|1/2-1/2|\*)'), ' ');
  final tokens = stripped.split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
  Position pos = Chess.initial;
  final result = <ParsedMove>[];
  var ply = 0;
  for (final token in tokens) {
    final move = pos.parseSan(token);
    if (move == null) break;
    ply += 1;
    final fenBefore = pos.fen;
    final side = pos.turn;
    final nextPos = pos.play(move);
    result.add(
      ParsedMove(
        ply: ply,
        san: token,
        uci: move.uci,
        fenBefore: fenBefore,
        fenAfter: nextPos.fen,
        side: side,
        move: move,
      ),
    );
    pos = nextPos;
  }
  return result;
}

double? _extractClock(List<String>? comments) {
  if (comments == null || comments.isEmpty) return null;
  final joined = comments.join(' ');
  final match = RegExp(r'\[%clk\s+(\d+):(\d+):(\d+(?:\.\d+)?)\]')
      .firstMatch(joined);
  if (match == null) return null;
  final h = double.tryParse(match.group(1)!) ?? 0;
  final m = double.tryParse(match.group(2)!) ?? 0;
  final s = double.tryParse(match.group(3)!) ?? 0;
  return h * 3600 + m * 60 + s;
}

/// Estimates non-pawn material on the board (used for endgame phase detection).
int nonPawnMaterial(Position pos) {
  var total = 0;
  for (final (_, piece) in pos.board.pieces) {
    switch (piece.role) {
      case Role.queen:
        total += 9;
      case Role.rook:
        total += 5;
      case Role.bishop:
      case Role.knight:
        total += 3;
      case Role.pawn:
      case Role.king:
        break;
    }
  }
  return total;
}

/// Determines the phase of a position given ply number and optional book exit ply.
GamePhase classifyPhase({
  required Position pos,
  required int ply,
  int bookExitPly = 16,
}) {
  final material = nonPawnMaterial(pos);
  final queensCount =
      pos.board.piecesOf(Side.white, Role.queen).size +
      pos.board.piecesOf(Side.black, Role.queen).size;
  if (material <= 24 || (queensCount == 0 && material <= 30)) {
    return GamePhase.endgame;
  }
  if (ply <= bookExitPly.clamp(10, 24)) {
    return GamePhase.opening;
  }
  return GamePhase.middlegame;
}

/// Converts a UCI string into a legal [Move] on [pos], or returns null.
Move? parseLegalUci(Position pos, String uci) {
  final move = Move.parse(uci.trim());
  if (move == null) return null;
  return pos.isLegal(move) ? move : null;
}

/// Converts a UCI move to SAN on [pos], falling back to the raw UCI if invalid.
String uciToSan(Position pos, String uci) {
  final move = parseLegalUci(pos, uci);
  if (move == null) return uci;
  return pos.makeSan(move).$2;
}

/// Formats a PV line (space-separated UCI moves) into concise SAN notation.
String formatPvAsSan(String fen, String pvUci, {int maxMoves = 5}) {
  var pos = tryParseFen(fen);
  if (pos == null) return pvUci;
  final out = <String>[];
  final ucis = pvUci
      .split(RegExp(r'\s+'))
      .where((s) => s.isNotEmpty)
      .take(maxMoves);
  for (final uci in ucis) {
    final move = parseLegalUci(pos!, uci);
    if (move == null) break;
    final (next, san) = pos.makeSan(move);
    final moveNum = pos.fullmoves;
    if (pos.turn == Side.white) {
      out.add('$moveNum. $san');
    } else if (out.isEmpty) {
      out.add('$moveNum... $san');
    } else {
      out.add(san);
    }
    pos = next is Chess ? next : null;
    if (pos == null) break;
  }
  return out.join(' ');
}

/// Extracts material balance from White's perspective (+3 means White is up a minor piece).
int materialBalanceWhite(Position pos) {
  int val(Role role) => switch (role) {
    Role.pawn => 1,
    Role.knight || Role.bishop => 3,
    Role.rook => 5,
    Role.queen => 9,
    Role.king => 0,
  };
  var score = 0;
  for (final (_, piece) in pos.board.pieces) {
    final v = val(piece.role);
    score += piece.color == Side.white ? v : -v;
  }
  return score;
}

/// Counts legal moves for UI interaction snapshot.
Map<Square, Set<Square>> legalMovesFor(Position pos) => makeLegalMoves(pos);

/// Builds a readable PGN from a header map and move list.
String exportPgn({
  required Map<String, String> headers,
  required List<String> sans,
  String result = '*',
}) {
  final buf = StringBuffer();
  for (final entry in headers.entries) {
    buf.writeln('[${entry.key} "${entry.value.replaceAll('"', '')}"]');
  }
  buf.writeln();
  for (var i = 0; i < sans.length; i++) {
    if (i.isEven) {
      buf.write('${(i ~/ 2) + 1}. ');
    }
    buf.write('${sans[i]} ');
  }
  buf.write(result);
  return buf.toString().trim();
}
