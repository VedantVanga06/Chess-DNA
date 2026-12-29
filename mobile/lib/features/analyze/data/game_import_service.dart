import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../../../core/chess/chess_utils.dart';
import '../../../core/chess/opening_classifier.dart';
import '../../../core/models/domain_models.dart';
import '../../../core/network/api_client.dart';

/// Filter options for importing games from Chess.com or Lichess.
class ImportOptions {
  const ImportOptions({
    this.maxGames = 300,
    this.since,
    this.until,
    this.speeds = const {'bullet', 'blitz', 'rapid', 'classical', 'daily'},
    this.ratedFilter = RatedFilter.all,
  });

  final int maxGames;
  final DateTime? since;
  final DateTime? until;
  final Set<String> speeds;
  final RatedFilter ratedFilter;
}

enum RatedFilter {
  all('All'),
  ratedOnly('Rated'),
  casualOnly('Casual');

  const RatedFilter(this.label);
  final String label;
}

/// Progress callback during multi-month archive or NDJSON streaming sync.
typedef ImportProgress = void Function(String statusMessage, int gamesFound);

/// Result of normalizing an import batch.
class ImportBatchResult {
  const ImportBatchResult({
    required this.games,
    required this.skippedDuplicates,
    required this.skippedVariants,
    required this.latestRating,
    required this.completedArchiveKeys,
  });

  final List<GameRecord> games;
  final int skippedDuplicates;
  final int skippedVariants;
  final int? latestRating;
  final List<String> completedArchiveKeys;
}

/// Handles Chess.com, Lichess, PGN, JSON, and NDJSON game imports cleanly.
class GameImportService {
  GameImportService({
    required ApiClient apiClient,
    required OpeningClassifier openingClassifier,
  }) : _api = apiClient,
       _openings = openingClassifier;

  final ApiClient _api;
  final OpeningClassifier _openings;
  static const _uuid = Uuid();

  static final _drawResults = {
    'agreed',
    'repetition',
    'stalemate',
    'insufficient',
    '50move',
    'timevsinsufficient',
    'draw',
  };
  static final _lossResults = {
    'checkmated',
    'timeout',
    'resigned',
    'lose',
    'abandoned',
    'kingofthehill',
    'threecheck',
    'bughousepartnerlose',
  };

  /// Validates Chess.com / Lichess usernames without over-restricting valid handles.
  static String? validateUsername(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 'Enter a player username.';
    if (!RegExp(r'^[A-Za-z0-9_-]{2,40}$').hasMatch(trimmed)) {
      return 'Use 2–40 letters, numbers, hyphens, or underscores.';
    }
    return null;
  }

  /// Imports games from Chess.com Published-Data API with incremental archive caching.
  Future<ImportBatchResult> fetchChessCom({
    required String username,
    required String profileId,
    required ImportOptions options,
    Set<String> alreadySyncedMonths = const {},
    CancelToken? cancelToken,
    ImportProgress? onProgress,
  }) async {
    final cleanUser = username.trim().toLowerCase();
    final err = validateUsername(cleanUser);
    if (err != null) throw AppException(err, code: 'invalid_username');

    onProgress?.call('Fetching Chess.com archive index…', 0);
    final base =
        'https://api.chess.com/pub/player/${Uri.encodeComponent(cleanUser)}/games/';
    final indexResp = await _api.get(
      Uri.parse('${base}archives'),
      cancelToken: cancelToken,
    );
    final decoded = jsonDecode(indexResp.body);
    if (decoded is! Map<String, dynamic> || decoded['archives'] is! List) {
      throw const AppException(
        'Unexpected response from Chess.com archives.',
        code: 'bad_payload',
      );
    }

    final archives = (decoded['archives'] as List)
        .map((e) => e.toString())
        .toList();
    if (archives.isEmpty) {
      throw const AppException(
        'No public game archives found for this player.',
        code: 'empty',
      );
    }

    final now = DateTime.now().toUtc();
    final currentMonthKey =
        '${now.year}-${now.month.toString().padLeft(2, '0')}';

    final rawGames = <Map<String, dynamic>>[];
    final completedKeys = <String>[];
    var monthsFetched = 0;

    for (final url in archives.reversed) {
      if (cancelToken?.isCancelled ?? false) {
        throw const AppException('Import cancelled.', code: 'cancelled');
      }
      final match = RegExp(r'/games/(\d{4})/(\d{2})$').firstMatch(url);
      if (match == null) continue;
      final year = int.parse(match.group(1)!);
      final month = int.parse(match.group(2)!);
      final monthKey = '$year-${month.toString().padLeft(2, '0')}';

      // Respect configured date boundaries
      if (options.since != null) {
        final monthEnd = DateTime.utc(year, month + 1, 1);
        if (monthEnd.isBefore(options.since!.toUtc())) break;
      }
      if (options.until != null) {
        final monthStart = DateTime.utc(year, month, 1);
        if (monthStart.isAfter(options.until!.toUtc())) continue;
      }

      // Incremental sync: skip fully archived past months already downloaded
      if (monthKey != currentMonthKey &&
          alreadySyncedMonths.contains(monthKey)) {
        continue;
      }

      onProgress?.call('Downloading Chess.com $monthKey…', rawGames.length);
      final monthResp = await _api.get(
        Uri.parse('$base$year/$month'),
        cancelToken: cancelToken,
      );
      monthsFetched += 1;
      final monthData = jsonDecode(monthResp.body);
      if (monthData is Map<String, dynamic> && monthData['games'] is List) {
        for (final item in (monthData['games'] as List)) {
          if (item is Map<String, dynamic>) rawGames.add(item);
        }
      }
      if (monthKey != currentMonthKey) {
        completedKeys.add(monthKey);
      }

      // Respect max games budget without silent 150-game truncation (default 300, configurable higher)
      if (rawGames.length >= options.maxGames) break;
      // Gentle pause between archive fetches
      if (monthsFetched >= 1) {
        await Future<void>.delayed(const Duration(milliseconds: 120));
      }
    }

    final normalized = normalizeRawGames(
      rawGames,
      username: cleanUser,
      platform: 'chesscom',
      profileId: profileId,
      options: options,
    );
    return ImportBatchResult(
      games: normalized.games,
      skippedDuplicates: normalized.skippedDuplicates,
      skippedVariants: normalized.skippedVariants,
      latestRating: normalized.latestRating,
      completedArchiveKeys: completedKeys,
    );
  }

  /// Imports games from Lichess NDJSON streaming API (supports clocks, openings, evals).
  Future<ImportBatchResult> fetchLichess({
    required String username,
    required String profileId,
    required ImportOptions options,
    CancelToken? cancelToken,
    ImportProgress? onProgress,
  }) async {
    final cleanUser = username.trim();
    final err = validateUsername(cleanUser);
    if (err != null) throw AppException(err, code: 'invalid_username');

    final params = <String, String>{
      'max': options.maxGames.clamp(1, 2000).toString(),
      'opening': 'true',
      'pgnInJson': 'true',
      'clocks': 'true',
      'evals': 'true',
    };
    if (options.since != null) {
      params['since'] = options.since!
          .toUtc()
          .millisecondsSinceEpoch
          .toString();
    }
    if (options.until != null) {
      params['until'] = options.until!
          .toUtc()
          .millisecondsSinceEpoch
          .toString();
    }
    if (options.ratedFilter == RatedFilter.ratedOnly) params['rated'] = 'true';
    if (options.ratedFilter == RatedFilter.casualOnly) {
      params['rated'] = 'false';
    }
    if (options.speeds.isNotEmpty && options.speeds.length < 5) {
      params['perfType'] = options.speeds.join(',');
    }

    final uri = Uri.https(
      'lichess.org',
      '/api/games/user/${Uri.encodeComponent(cleanUser)}',
      params,
    );
    onProgress?.call('Streaming Lichess games for $cleanUser…', 0);
    final text = await _api.getStreamedText(
      uri,
      accept: 'application/x-ndjson',
      cancelToken: cancelToken,
      onProgress: (bytes) {
        onProgress?.call(
          'Downloading ${(bytes / 1024).toStringAsFixed(0)} KB…',
          0,
        );
      },
    );

    final rawGames = parseArchiveText(text);
    onProgress?.call('Normalizing ${rawGames.length} games…', rawGames.length);
    return normalizeRawGames(
      rawGames,
      username: cleanUser,
      platform: 'lichess',
      profileId: profileId,
      options: options,
    );
  }

  /// Parses JSON array, Chess.com `{games:[...]}`, single game JSON, or NDJSON text.
  List<Map<String, dynamic>> parseArchiveText(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return const [];
    if (trimmed.length > 25 * 1024 * 1024) {
      throw const AppException(
        'Archive exceeds the 25 MB safety limit.',
        code: 'too_large',
      );
    }

    // Try JSON first
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is List) {
        return decoded.whereType<Map<String, dynamic>>().toList(
          growable: false,
        );
      }
      if (decoded is Map<String, dynamic>) {
        if (decoded['games'] is List) {
          return (decoded['games'] as List)
              .whereType<Map<String, dynamic>>()
              .toList(growable: false);
        }
        if (decoded.containsKey('players') || decoded.containsKey('white')) {
          return [decoded];
        }
      }
    } catch (_) {
      // Fall through to NDJSON
    }

    final lines = trimmed
        .split(RegExp(r'\r?\n'))
        .where((l) => l.trim().isNotEmpty);
    final results = <Map<String, dynamic>>[];
    for (final line in lines) {
      try {
        final obj = jsonDecode(line);
        if (obj is Map<String, dynamic>) results.add(obj);
      } catch (_) {
        throw const AppException(
          'Invalid JSON or NDJSON archive format.',
          code: 'bad_archive',
        );
      }
    }
    if (results.isEmpty) {
      throw const AppException(
        'No game records found in this archive.',
        code: 'empty_archive',
      );
    }
    return results;
  }

  /// Parses a single- or multi-game PGN file safely into [GameRecord]s.
  ImportBatchResult importPgnText({
    required String pgnText,
    required String username,
    String? profileId,
  }) {
    if (pgnText.length > 25 * 1024 * 1024) {
      throw const AppException(
        'PGN file exceeds the 25 MB safety limit.',
        code: 'too_large',
      );
    }
    final chunks = splitMultiPgn(pgnText);
    if (chunks.isEmpty) {
      throw const AppException('No valid PGN games found.', code: 'empty_pgn');
    }
    final target = username.trim().toLowerCase();
    final games = <GameRecord>[];
    final seen = <String>{};
    var dupes = 0;
    var variants = 0;
    int? latestRating;

    for (var i = 0; i < chunks.length; i++) {
      final chunk = chunks[i];
      final headers = parsePgnHeaders(chunk);
      final variant = (headers['Variant'] ?? '').toLowerCase();
      if (variant.isNotEmpty && variant != 'standard') {
        variants += 1;
        continue;
      }

      final whiteName = headers['White']?.trim() ?? 'White';
      final blackName = headers['Black']?.trim() ?? 'Black';
      String playerColor = 'white';
      if (target.isNotEmpty) {
        if (blackName.toLowerCase() == target) {
          playerColor = 'black';
        } else if (whiteName.toLowerCase() != target) {
          // If username doesn't match either header, assume White for standalone PGN study
          playerColor = 'white';
        }
      }

      final rawRes = headers['Result']?.trim() ?? '*';
      String? result;
      if (rawRes == '1-0') {
        result = playerColor == 'white' ? 'win' : 'loss';
      } else if (rawRes == '0-1') {
        result = playerColor == 'black' ? 'win' : 'loss';
      } else if (rawRes == '1/2-1/2') {
        result = 'draw';
      } else {
        result = 'draw';
      }

      final moves = parsePgnMainline(chunk);
      final match = _openings.classifySans(
        moves.map((m) => m.san).toList(growable: false),
      );
      final openingName = match.name != 'Unknown'
          ? match.name
          : (headers['Opening'] ?? 'Unknown');
      final openingFamily = match.family != 'Unknown'
          ? match.family
          : (openingName.contains(':')
                ? openingName.split(':').first.trim()
                : openingName);
      final eco = match.eco.isNotEmpty ? match.eco : headers['ECO'];

      final whiteRating = int.tryParse(headers['WhiteElo'] ?? '');
      final blackRating = int.tryParse(headers['BlackElo'] ?? '');
      final dateStr = headers['UTCDate'] ?? headers['Date'] ?? '';
      final playedAt =
          _parsePgnDate(dateStr, headers['UTCTime']) ?? DateTime.now();

      final tc = headers['TimeControl'];
      final speed = _classifySpeedFromTimeControl(tc);
      final rawSite = headers['Site']?.trim() ?? '';
      final extId = rawSite.isNotEmpty && rawSite != '?'
          ? rawSite
          : '${whiteName}_${blackName}_${dateStr}_$i';
      if (!seen.add(extId)) {
        dupes += 1;
        continue;
      }

      final clocks = moves.map((m) => m.clockSeconds).toList();
      final hasClocks = clocks.any((c) => c != null);
      final record = GameRecord(
        id: _uuid.v4(),
        profileId: profileId,
        platform: 'pgn',
        externalId: extId,
        whiteName: whiteName,
        blackName: blackName,
        whiteRating: whiteRating,
        blackRating: blackRating,
        playerColor: playerColor,
        result: result,
        termination: headers['Termination'],
        speed: speed,
        timeControl: tc,
        rated: true,
        playedAt: playedAt,
        plyCount: moves.length,
        eco: eco,
        openingName: openingName,
        openingFamily: openingFamily,
        pgn: chunk,
        clocksJson: hasClocks ? jsonEncode(clocks) : null,
        url:
            headers['Link'] ??
            (headers['Site']?.startsWith('http') == true
                ? headers['Site']
                : null),
        createdAt: DateTime.now(),
      );
      games.add(record);
      latestRating ??= record.playerRating;
    }

    if (games.isEmpty) {
      throw const AppException(
        'No standard completed PGN games could be imported.',
        code: 'empty_pgn',
      );
    }
    games.sort((a, b) => b.playedAt.compareTo(a.playedAt));
    return ImportBatchResult(
      games: games,
      skippedDuplicates: dupes,
      skippedVariants: variants,
      latestRating: latestRating,
      completedArchiveKeys: const [],
    );
  }

  /// Normalizes Chess.com JSON or Lichess NDJSON maps (ported & expanded from web `core.js`).
  ImportBatchResult normalizeRawGames(
    List<Map<String, dynamic>> raw, {
    required String username,
    required String platform,
    String? profileId,
    ImportOptions options = const ImportOptions(),
  }) {
    final user = username.trim().toLowerCase();
    if (user.isEmpty) {
      throw const AppException(
        'Enter the player username.',
        code: 'invalid_username',
      );
    }

    final games = <GameRecord>[];
    final seen = <String>{};
    var skippedDupes = 0;
    var skippedVariants = 0;

    for (final g in raw) {
      final rules = g['rules']?.toString().toLowerCase();
      final variant = g['variant']?.toString().toLowerCase();
      if ((rules != null && rules != 'chess') ||
          (variant != null && variant != 'standard')) {
        skippedVariants += 1;
        continue;
      }

      final isLichess = g['players'] is Map<String, dynamic>;
      final white =
          (isLichess ? g['players']['white'] : g['white'])
              as Map<String, dynamic>?;
      final black =
          (isLichess ? g['players']['black'] : g['black'])
              as Map<String, dynamic>?;
      if (white == null || black == null) continue;

      String nameOf(Map<String, dynamic> side) {
        final u =
            side['username'] ??
            (side['user'] is Map
                ? (side['user']['name'] ?? side['user']['id'])
                : null);
        return u?.toString().trim() ?? '';
      }

      final wName = nameOf(white);
      final bName = nameOf(black);
      String? color;
      if (wName.toLowerCase() == user) {
        color = 'white';
      } else if (bName.toLowerCase() == user) {
        color = 'black';
      } else {
        continue;
      }

      final pSide = color == 'white' ? white : black;
      String? result;
      String? termination;
      if (isLichess) {
        final winner = g['winner']?.toString();
        final status = g['status']?.toString() ?? '';
        termination = status;
        if (winner == 'white' || winner == 'black') {
          result = winner == color ? 'win' : 'loss';
        } else if (status == 'draw' || status == 'stalemate') {
          result = 'draw';
        }
      } else {
        final r = pSide['result']?.toString() ?? '';
        termination = r;
        if (r == 'win') {
          result = 'win';
        } else if (_drawResults.contains(r)) {
          result = 'draw';
        } else if (_lossResults.contains(r)) {
          result = 'loss';
        }
      }
      if (result == null) continue;

      final extId = (g['uuid'] ?? g['id'] ?? g['url'] ?? '').toString().trim();
      if (extId.isNotEmpty && !seen.add(extId)) {
        skippedDupes += 1;
        continue;
      }

      final rated = g['rated'] is bool ? g['rated'] as bool : true;
      if (options.ratedFilter == RatedFilter.ratedOnly && !rated) continue;
      if (options.ratedFilter == RatedFilter.casualOnly && rated) continue;

      final speed = (g['time_class'] ?? g['speed'] ?? 'unknown')
          .toString()
          .toLowerCase();
      if (options.speeds.isNotEmpty &&
          speed != 'unknown' &&
          !options.speeds.contains(speed)) {
        continue;
      }

      final tsMs = g['end_time'] is num
          ? ((g['end_time'] as num) * 1000).round()
          : (g['createdAt'] is num ? (g['createdAt'] as num).round() : 0);
      final playedAt = tsMs > 0
          ? DateTime.fromMillisecondsSinceEpoch(tsMs, isUtc: true).toLocal()
          : DateTime.now();

      if (options.since != null && playedAt.isBefore(options.since!)) continue;
      if (options.until != null && playedAt.isAfter(options.until!)) continue;

      final pgn = g['pgn']?.toString();
      final fallbackOpening = g['opening'] is Map
          ? g['opening']['name']?.toString()
          : (g['opening'] is String ? g['opening'] as String : null);
      final fallbackEco = g['opening'] is Map
          ? g['opening']['eco']?.toString()
          : null;

      final OpeningMatch openingMatch;
      int plyCount = 0;
      String? clocksJson;

      if (pgn != null && pgn.trim().isNotEmpty) {
        final parsedMoves = parsePgnMainline(pgn);
        plyCount = parsedMoves.length;
        openingMatch = parsedMoves.isNotEmpty
            ? _openings.classifySans(
                parsedMoves.map((m) => m.san).toList(growable: false),
              )
            : _openings.classifyPgn(
                pgn,
                fallbackEco: fallbackEco,
                fallbackName: fallbackOpening,
              );
        if (g['clocks'] is List) {
          // Lichess centiseconds -> seconds
          final secList = (g['clocks'] as List)
              .map((c) => c is num ? c / 100.0 : null)
              .toList(growable: false);
          clocksJson = jsonEncode(secList);
        } else if (parsedMoves.any((m) => m.clockSeconds != null)) {
          clocksJson = jsonEncode(
            parsedMoves.map((m) => m.clockSeconds).toList(growable: false),
          );
        }
      } else {
        openingMatch = _openings.classifyPgn(
          '',
          fallbackEco: fallbackEco,
          fallbackName: fallbackOpening,
        );
        if (g['moves'] is String) {
          plyCount = (g['moves'] as String)
              .trim()
              .split(RegExp(r'\s+'))
              .where((s) => s.isNotEmpty)
              .length;
        }
      }

      final openingName = openingMatch.name != 'Unknown'
          ? openingMatch.name
          : (fallbackOpening?.trim().isNotEmpty == true
                ? fallbackOpening!.trim()
                : 'Unknown');
      final openingFamily = openingMatch.family != 'Unknown'
          ? openingMatch.family
          : (openingName.contains(':')
                ? openingName.split(':').first.trim()
                : openingName);
      final eco = openingMatch.eco.isNotEmpty ? openingMatch.eco : fallbackEco;

      final whiteRating = (white['rating'] as num?)?.toInt();
      final blackRating = (black['rating'] as num?)?.toInt();

      final tc = isLichess && g['clock'] is Map
          ? '${g['clock']['initial']}+${g['clock']['increment']}'
          : g['time_control']?.toString();
      final url =
          g['url']?.toString() ??
          (isLichess && g['id'] != null
              ? 'https://lichess.org/${g['id']}'
              : null);

      games.add(
        GameRecord(
          id: _uuid.v4(),
          profileId: profileId,
          platform: platform,
          externalId: extId.isNotEmpty ? extId : _uuid.v4(),
          whiteName: wName.isNotEmpty ? wName : 'White',
          blackName: bName.isNotEmpty ? bName : 'Black',
          whiteRating: whiteRating,
          blackRating: blackRating,
          playerColor: color,
          result: result,
          termination: termination,
          speed: speed,
          timeControl: tc,
          rated: rated,
          playedAt: playedAt,
          plyCount: plyCount,
          eco: eco,
          openingName: openingName,
          openingFamily: openingFamily,
          pgn: pgn,
          clocksJson: clocksJson,
          url: url,
          providerEvalPresent:
              g['analysis'] is List && (g['analysis'] as List).isNotEmpty,
          createdAt: DateTime.now(),
        ),
      );
    }

    games.sort((a, b) => b.playedAt.compareTo(a.playedAt));
    final capped = games.take(options.maxGames).toList(growable: false);
    final latestRating = capped
        .where((g) => g.playerRating != null)
        .firstOrNull
        ?.playerRating;

    return ImportBatchResult(
      games: capped,
      skippedDuplicates: skippedDupes,
      skippedVariants: skippedVariants,
      latestRating: latestRating,
      completedArchiveKeys: const [],
    );
  }

  /// Clearly labeled fictional demo dataset (preserved concept from original web MVP)
  /// with real legal chess PGNs so users can test Review, Analytics, and DNA immediately.
  ImportBatchResult buildFictionalDemoGames({required String profileId}) {
    final samples = [
      (
        opening: 'Italian Game',
        eco: 'C50',
        speed: 'rapid',
        color: 'white',
        result: 'win',
        wR: 1320,
        bR: 1305,
        pgn: '1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5 4. c3 Nf6 5. d4 exd4 6. cxd4 Bb4+ 7. Bd2 Nxe4 8. Bxb4 Nxb4 9. Bxf7+ Kxf7 10. Qb3+ d5 11. Qxb4 Re8 12. O-O Kg8 13. Nc3 1-0',
      ),
      (
        opening: 'Caro-Kann Defense',
        eco: 'B12',
        speed: 'rapid',
        color: 'black',
        result: 'loss',
        wR: 1380,
        bR: 1325,
        pgn: '1. e4 c6 2. d4 d5 3. e5 Bf5 4. Nf3 e6 5. Be2 c5 6. Be3 cxd4 7. Nxd4 Ne7 8. O-O Nbc6 9. f4 Nxd4 10. Bxd4 Nc6 11. c3 Be7 12. Nd2 1-0',
      ),
      (
        opening: 'London System',
        eco: 'D02',
        speed: 'blitz',
        color: 'white',
        result: 'win',
        wR: 1295,
        bR: 1270,
        pgn: '1. d4 d5 2. Bf4 Nf6 3. e3 e6 4. Nf3 c5 5. c3 Nc6 6. Nbd2 Bd6 7. Bg3 O-O 8. Bd3 Re8 9. Ne5 Bxe5 10. dxe5 Nd7 11. f4 1-0',
      ),
      (
        opening: 'Sicilian Defense',
        eco: 'B20',
        speed: 'blitz',
        color: 'black',
        result: 'win',
        wR: 1310,
        bR: 1302,
        pgn: '1. e4 c5 2. Nf3 d6 3. d4 cxd4 4. Nxd4 Nf6 5. Nc3 a6 6. Be3 e6 7. f3 b5 8. Qd2 Nbd7 9. g4 Nb6 10. O-O-O Bb7 0-1',
      ),
      (
        opening: "Queen's Gambit Declined",
        eco: 'D35',
        speed: 'rapid',
        color: 'white',
        result: 'draw',
        wR: 1340,
        bR: 1355,
        pgn: '1. d4 d5 2. c4 e6 3. Nc3 Nf6 4. cxd5 exd5 5. Bg5 Be7 6. e3 O-O 7. Bd3 c6 8. Qc2 Nbd7 9. Nf3 Re8 10. O-O Nf8 1/2-1/2',
      ),
      (
        opening: 'French Defense',
        eco: 'C00',
        speed: 'blitz',
        color: 'black',
        result: 'loss',
        wR: 1365,
        bR: 1300,
        pgn: '1. e4 e6 2. d4 d5 3. Nc3 Bb4 4. e5 c5 5. a3 Bxc3+ 6. bxc3 Ne7 7. Qg4 Qc7 8. Qxg7 Rg8 9. Qxh7 cxd4 10. Ne2 1-0',
      ),
    ];

    final now = DateTime.now();
    final games = <GameRecord>[];
    for (var i = 0; i < 24; i++) {
      final s = samples[i % samples.length];
      final played = now.subtract(Duration(hours: (i + 1) * 19));
      final drift = (24 - i) * 3;
      final res = (i == 7 || i == 15) ? 'loss' : (i == 11 ? 'draw' : s.result);
      final wR = s.color == 'white' ? s.wR + drift : s.wR;
      final bR = s.color == 'black' ? s.bR + drift : s.bR;
      final moves = parsePgnMainline(s.pgn);
      final match = _openings.classifySans(
        moves.map((m) => m.san).toList(growable: false),
      );
      final clocks = List<double>.generate(
        moves.length,
        (idx) =>
            (s.speed == 'rapid' ? 600.0 : 180.0) -
            idx * (s.speed == 'rapid' ? 14.0 : 6.0),
      ).map((v) => v < 12 ? 12.0 : v).toList();

      games.add(
        GameRecord(
          id: 'demo-game-$i',
          profileId: profileId,
          platform: 'demo',
          externalId: 'demo-ext-$i',
          whiteName: s.color == 'white' ? 'Demo Player' : 'Club Rival ${i + 1}',
          blackName: s.color == 'black' ? 'Demo Player' : 'Club Rival ${i + 1}',
          whiteRating: wR,
          blackRating: bR,
          playerColor: s.color,
          result: res,
          termination: res == 'draw' ? 'agreed' : 'resigned',
          speed: s.speed,
          timeControl: s.speed == 'rapid' ? '600' : '180+2',
          rated: true,
          playedAt: played,
          plyCount: moves.length,
          eco: match.eco.isNotEmpty ? match.eco : s.eco,
          openingName: match.name != 'Unknown' ? match.name : s.opening,
          openingFamily: match.family != 'Unknown' ? match.family : s.opening,
          pgn: s.pgn,
          clocksJson: jsonEncode(clocks),
          createdAt: now,
        ),
      );
    }

    return ImportBatchResult(
      games: games,
      skippedDuplicates: 0,
      skippedVariants: 0,
      latestRating: games.first.playerRating,
      completedArchiveKeys: const [],
    );
  }

  static DateTime? _parsePgnDate(String date, String? time) {
    final m = RegExp(r'^(\d{4})\.(\d{2})\.(\d{2})$').firstMatch(date.trim());
    if (m == null) return null;
    final y = int.parse(m.group(1)!);
    final mo = int.parse(m.group(2)!);
    final d = int.parse(m.group(3)!);
    var h = 12, mi = 0, s = 0;
    if (time != null) {
      final tm = RegExp(r'^(\d{2}):(\d{2}):(\d{2})$').firstMatch(time.trim());
      if (tm != null) {
        h = int.parse(tm.group(1)!);
        mi = int.parse(tm.group(2)!);
        s = int.parse(tm.group(3)!);
      }
    }
    return DateTime.utc(y, mo, d, h, mi, s).toLocal();
  }

  static String _classifySpeedFromTimeControl(String? tc) {
    if (tc == null || tc.isEmpty || tc == '-') return 'unknown';
    final parts = tc.split('+');
    final base = int.tryParse(parts.first) ?? 0;
    final inc = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    final est = base + inc * 40;
    if (est < 180) return 'bullet';
    if (est < 600) return 'blitz';
    if (est < 1800) return 'rapid';
    return 'classical';
  }
}
