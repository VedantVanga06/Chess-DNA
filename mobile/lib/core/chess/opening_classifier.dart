import 'package:flutter/services.dart';

import 'chess_utils.dart';

/// ECO opening entry sourced from CC0 `lichess-org/chess-openings`.
class OpeningEntry {
  const OpeningEntry({
    required this.eco,
    required this.name,
    required this.pgn,
    required this.plyCount,
  });

  final String eco;
  final String name;
  final String pgn;
  final int plyCount;

  String get family {
    final idx = name.indexOf(':');
    return idx > 0 ? name.substring(0, idx).trim() : name;
  }
}

/// Result of classifying a game against the CC0 ECO opening database.
class OpeningMatch {
  const OpeningMatch({
    required this.eco,
    required this.name,
    required this.family,
    required this.bookExitPly,
    this.pgnLine,
  });

  final String eco;
  final String name;
  final String family;
  final int bookExitPly;
  final String? pgnLine;

  static const unknown = OpeningMatch(
    eco: '',
    name: 'Unknown',
    family: 'Unknown',
    bookExitPly: 0,
  );
}

/// Fast longest-prefix classifier built from the 3,870 CC0 Lichess ECO lines.
class OpeningClassifier {
  OpeningClassifier._(this._bySanLine);

  final Map<String, OpeningEntry> _bySanLine;

  int get entryCount => _bySanLine.length;

  /// Loads all five ECO volumes (`a.tsv` through `e.tsv`) from Flutter assets.
  static Future<OpeningClassifier> loadFromAssets() async {
    final buffer = StringBuffer();
    for (final vol in const ['a', 'b', 'c', 'd', 'e']) {
      buffer.writeln(await rootBundle.loadString('assets/openings/$vol.tsv'));
    }
    return fromTsvString(buffer.toString());
  }

  /// Parses TSV content (`eco\tname\tpgn`) into an indexed classifier.
  static OpeningClassifier fromTsvString(String tsv) {
    final map = <String, OpeningEntry>{};
    for (final rawLine in tsv.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('eco\t')) continue;
      final parts = line.split('\t');
      if (parts.length < 3) continue;
      final eco = parts[0].trim();
      final name = parts[1].trim();
      final pgn = parts[2].trim();
      final key = _normalizeMoves(pgn);
      if (key.isEmpty) continue;
      final ply = key.split(' ').length;
      map[key] = OpeningEntry(eco: eco, name: name, pgn: pgn, plyCount: ply);
    }
    return OpeningClassifier._(map);
  }

  /// Classifies a sequence of SAN moves by stepping backwards to the deepest match.
  OpeningMatch classifySans(List<String> sans) {
    if (sans.isEmpty) return OpeningMatch.unknown;
    final maxCheck = sans.length > 36 ? 36 : sans.length;
    final cleaned = sans
        .take(maxCheck)
        .map(_stripDecorations)
        .toList(growable: false);
    for (var len = maxCheck; len >= 1; len--) {
      final key = cleaned.take(len).join(' ');
      final hit = _bySanLine[key];
      if (hit != null) {
        return OpeningMatch(
          eco: hit.eco,
          name: hit.name,
          family: hit.family,
          bookExitPly: len,
          pgnLine: hit.pgn,
        );
      }
    }
    return OpeningMatch.unknown;
  }

  /// Classifies directly from raw PGN text, falling back to header metadata.
  OpeningMatch classifyPgn(
    String pgn, {
    String? fallbackEco,
    String? fallbackName,
  }) {
    final moves = parsePgnMainline(pgn);
    if (moves.isNotEmpty) {
      final match = classifySans(
        moves.map((m) => m.san).toList(growable: false),
      );
      if (match.name != 'Unknown') return match;
    }
    final headers = parsePgnHeaders(pgn);
    final eco =
        (fallbackEco?.isNotEmpty == true ? fallbackEco : headers['ECO']) ?? '';
    var name = fallbackName?.trim() ?? '';
    if (name.isEmpty) name = headers['Opening']?.trim() ?? '';
    if (name.isEmpty) {
      final ecoUrl = headers['ECOUrl'] ?? '';
      if (ecoUrl.isNotEmpty) {
        final slug =
            ecoUrl.split('/').where((s) => s.isNotEmpty).lastOrNull ?? '';
        name = slug.replaceAll('-', ' ').trim();
      }
    }
    if (name.isEmpty) {
      return eco.isNotEmpty
          ? OpeningMatch(eco: eco, name: eco, family: eco, bookExitPly: 8)
          : OpeningMatch.unknown;
    }
    final colon = name.indexOf(':');
    final family = colon > 0 ? name.substring(0, colon).trim() : name;
    return OpeningMatch(eco: eco, name: name, family: family, bookExitPly: 8);
  }

  /// Returns top matching openings for search/explorer.
  List<OpeningEntry> search(String query, {int limit = 25}) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return _bySanLine.values.take(limit).toList(growable: false);
    return _bySanLine.values
        .where(
          (e) =>
              e.name.toLowerCase().contains(q) ||
              e.eco.toLowerCase().startsWith(q),
        )
        .take(limit)
        .toList(growable: false);
  }

  static String _normalizeMoves(String pgn) {
    final cleaned = pgn
        .replaceAll(RegExp(r'\d+\.+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty) return '';
    return cleaned
        .split(' ')
        .map(_stripDecorations)
        .where((t) => t.isNotEmpty)
        .join(' ');
  }

  static String _stripDecorations(String san) =>
      san.replaceAll(RegExp(r'[!?]+$'), '').trim();
}
