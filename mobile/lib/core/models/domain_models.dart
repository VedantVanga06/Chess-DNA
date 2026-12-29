import 'package:flutter/foundation.dart';

/// Connected Chess.com or Lichess player profile (public usernames only).
@immutable
class PlayerProfile {
  const PlayerProfile({
    required this.id,
    required this.platform,
    required this.username,
    required this.displayName,
    this.latestRating,
    this.lastSyncedAt,
    required this.createdAt,
  });

  final String id;
  final String platform; // 'chesscom' | 'lichess' | 'local'
  final String username;
  final String displayName;
  final int? latestRating;
  final DateTime? lastSyncedAt;
  final DateTime createdAt;

  String get platformLabel => switch (platform) {
    'chesscom' => 'Chess.com',
    'lichess' => 'Lichess',
    _ => 'Local / PGN',
  };

  Map<String, Object?> toDbMap() => {
    'id': id,
    'platform': platform,
    'username': username,
    'display_name': displayName,
    'latest_rating': latestRating,
    'last_synced_at': lastSyncedAt?.millisecondsSinceEpoch,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  factory PlayerProfile.fromDbMap(Map<String, Object?> m) => PlayerProfile(
    id: m['id']! as String,
    platform: m['platform']! as String,
    username: m['username']! as String,
    displayName: m['display_name']! as String,
    latestRating: m['latest_rating'] as int?,
    lastSyncedAt: m['last_synced_at'] != null
        ? DateTime.fromMillisecondsSinceEpoch(m['last_synced_at']! as int)
        : null,
    createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at']! as int),
  );
}

/// Normalized standard chess game persisted locally in SQLite.
@immutable
class GameRecord {
  const GameRecord({
    required this.id,
    this.profileId,
    required this.platform,
    required this.externalId,
    required this.whiteName,
    required this.blackName,
    this.whiteRating,
    this.blackRating,
    required this.playerColor,
    required this.result,
    this.termination,
    required this.speed,
    this.timeControl,
    required this.rated,
    required this.playedAt,
    required this.plyCount,
    this.eco,
    required this.openingName,
    required this.openingFamily,
    this.pgn,
    this.clocksJson,
    this.url,
    this.analysisDepth,
    this.analysisMode,
    this.playerAccuracy,
    this.opponentAccuracy,
    this.providerEvalPresent = false,
    required this.createdAt,
  });

  final String id;
  final String? profileId;
  final String platform; // 'chesscom' | 'lichess' | 'pgn' | 'demo'
  final String externalId;
  final String whiteName;
  final String blackName;
  final int? whiteRating;
  final int? blackRating;
  final String playerColor; // 'white' | 'black'
  final String result; // 'win' | 'loss' | 'draw'
  final String? termination;
  final String
  speed; // 'bullet' | 'blitz' | 'rapid' | 'classical' | 'daily' | 'unknown'
  final String? timeControl;
  final bool rated;
  final DateTime playedAt;
  final int plyCount;
  final String? eco;
  final String openingName;
  final String openingFamily;
  final String? pgn;
  final String? clocksJson;
  final String? url;
  final int? analysisDepth;
  final String? analysisMode;
  final double? playerAccuracy;
  final double? opponentAccuracy;
  final bool providerEvalPresent;
  final DateTime createdAt;

  bool get isAnalyzed => analysisDepth != null && analysisDepth! > 0;
  int? get playerRating => playerColor == 'white' ? whiteRating : blackRating;
  int? get opponentRating => playerColor == 'white' ? blackRating : whiteRating;
  String get opponentName => playerColor == 'white' ? blackName : whiteName;
  int get moveCount => (plyCount + 1) ~/ 2;

  int? get ratingDiff {
    final pr = playerRating;
    final or = opponentRating;
    if (pr == null || or == null) return null;
    return or - pr; // positive means opponent was stronger
  }

  Map<String, Object?> toDbMap() => {
    'id': id,
    'profile_id': profileId,
    'platform': platform,
    'external_id': externalId,
    'white_name': whiteName,
    'black_name': blackName,
    'white_rating': whiteRating,
    'black_rating': blackRating,
    'player_color': playerColor,
    'result': result,
    'termination': termination,
    'speed': speed,
    'time_control': timeControl,
    'rated': rated ? 1 : 0,
    'played_at': playedAt.millisecondsSinceEpoch,
    'ply_count': plyCount,
    'eco': eco,
    'opening_name': openingName,
    'opening_family': openingFamily,
    'pgn': pgn,
    'clocks_json': clocksJson,
    'url': url,
    'analysis_depth': analysisDepth,
    'analysis_mode': analysisMode,
    'player_accuracy': playerAccuracy,
    'opponent_accuracy': opponentAccuracy,
    'provider_eval_present': providerEvalPresent ? 1 : 0,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  factory GameRecord.fromDbMap(Map<String, Object?> m) => GameRecord(
    id: m['id']! as String,
    profileId: m['profile_id'] as String?,
    platform: m['platform']! as String,
    externalId: m['external_id']! as String,
    whiteName: m['white_name']! as String,
    blackName: m['black_name']! as String,
    whiteRating: m['white_rating'] as int?,
    blackRating: m['black_rating'] as int?,
    playerColor: m['player_color']! as String,
    result: m['result']! as String,
    termination: m['termination'] as String?,
    speed: m['speed']! as String,
    timeControl: m['time_control'] as String?,
    rated: (m['rated'] as int? ?? 1) == 1,
    playedAt: DateTime.fromMillisecondsSinceEpoch(m['played_at']! as int),
    plyCount: (m['ply_count'] as int?) ?? 0,
    eco: m['eco'] as String?,
    openingName: (m['opening_name'] as String?) ?? 'Unknown',
    openingFamily: (m['opening_family'] as String?) ?? 'Unknown',
    pgn: m['pgn'] as String?,
    clocksJson: m['clocks_json'] as String?,
    url: m['url'] as String?,
    analysisDepth: m['analysis_depth'] as int?,
    analysisMode: m['analysis_mode'] as String?,
    playerAccuracy: (m['player_accuracy'] as num?)?.toDouble(),
    opponentAccuracy: (m['opponent_accuracy'] as num?)?.toDouble(),
    providerEvalPresent: (m['provider_eval_present'] as int? ?? 0) == 1,
    createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at']! as int),
  );
}

/// Curated, daily, or personal mistake puzzle.
@immutable
class PuzzleRecord {
  const PuzzleRecord({
    required this.id,
    required this.source,
    required this.fen,
    this.setupMoveUci,
    required this.solutionUci,
    required this.rating,
    required this.themes,
    this.openingTags = const [],
    this.explanation,
    required this.difficulty,
    this.sourceGameId,
    this.sourcePly,
    this.isDaily = false,
    this.dailyDate,
    this.popularity = 90,
    this.plays = 0,
  });

  final String id;
  final String
  source; // 'lichess_starter' | 'lichess_daily' | 'lichess_pack' | 'personal'
  final String fen; // Position BEFORE setupMoveUci (if setupMoveUci != null) or puzzle start FEN
  final String? setupMoveUci; // Opponent's blunder that triggers the puzzle
  final List<String>
  solutionUci; // Player move, opponent reply, player move, ...
  final int rating;
  final List<String> themes;
  final List<String> openingTags;
  final String? explanation;
  final String difficulty; // 'beginner' | 'intermediate' | 'advanced'
  final String? sourceGameId;
  final int? sourcePly;
  final bool isDaily;
  final String? dailyDate;
  final int popularity;
  final int plays;

  String get primaryThemeLabel =>
      themes.isEmpty ? 'Tactics' : puzzleThemeDisplayName(themes.first);

  Map<String, Object?> toDbMap() => {
    'id': id,
    'source': source,
    'fen': fen,
    'setup_move_uci': setupMoveUci,
    'solution_uci': solutionUci.join(' '),
    'rating': rating,
    'themes': themes.join(' '),
    'opening_tags': openingTags.join(' '),
    'explanation': explanation,
    'difficulty': difficulty,
    'source_game_id': sourceGameId,
    'source_ply': sourcePly,
    'is_daily': isDaily ? 1 : 0,
    'daily_date': dailyDate,
    'popularity': popularity,
    'plays': plays,
    'created_at': DateTime.now().millisecondsSinceEpoch,
  };

  factory PuzzleRecord.fromDbMap(Map<String, Object?> m) => PuzzleRecord(
    id: m['id']! as String,
    source: m['source']! as String,
    fen: m['fen']! as String,
    setupMoveUci: m['setup_move_uci'] as String?,
    solutionUci: (m['solution_uci']! as String)
        .split(' ')
        .where((s) => s.isNotEmpty)
        .toList(growable: false),
    rating: m['rating']! as int,
    themes: (m['themes']! as String)
        .split(' ')
        .where((s) => s.isNotEmpty)
        .toList(growable: false),
    openingTags: ((m['opening_tags'] as String?) ?? '')
        .split(' ')
        .where((s) => s.isNotEmpty)
        .toList(growable: false),
    explanation: m['explanation'] as String?,
    difficulty: m['difficulty']! as String,
    sourceGameId: m['source_game_id'] as String?,
    sourcePly: m['source_ply'] as int?,
    isDaily: (m['is_daily'] as int? ?? 0) == 1,
    dailyDate: m['daily_date'] as String?,
    popularity: (m['popularity'] as int?) ?? 90,
    plays: (m['plays'] as int?) ?? 0,
  );
}

String difficultyForRating(int rating) {
  if (rating < 1200) return 'beginner';
  if (rating < 1700) return 'intermediate';
  return 'advanced';
}

String puzzleThemeDisplayName(String tag) {
  const labels = {
    'mateIn1': 'Mate in 1',
    'mateIn2': 'Mate in 2',
    'mateIn3': 'Mate in 3',
    'fork': 'Fork',
    'pin': 'Pin',
    'skewer': 'Skewer',
    'discoveredAttack': 'Discovered Attack',
    'doubleCheck': 'Double Check',
    'hangingPiece': 'Hanging Piece',
    'deflection': 'Deflection',
    'attraction': 'Decoy / Attraction',
    'backRankMate': 'Back-Rank Mate',
    'defensiveMove': 'Defensive Move',
    'promotion': 'Promotion',
    'endgame': 'Endgame',
    'quietMove': 'Quiet Move',
    'sacrifice': 'Sacrifice',
    'kingsideAttack': 'Kingside Attack',
    'crushing': 'Tactical Combination',
    'advantage': 'Advantage',
    'rookEndgame': 'Rook Endgame',
    'personal_blunder': 'Your Mistake',
  };
  return labels[tag] ?? tag;
}
