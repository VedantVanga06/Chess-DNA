import 'dart:convert';
import 'dart:math' as math;

import '../../../core/models/domain_models.dart';

class SplitStats {
  const SplitStats({
    required this.label,
    required this.games,
    required this.wins,
    required this.draws,
    required this.losses,
    this.eco,
    this.avgRatingDiff,
    this.avgAccuracy,
  });

  final String label;
  final int games;
  final int wins;
  final int draws;
  final int losses;
  final String? eco;
  final double? avgRatingDiff;
  final double? avgAccuracy;

  double get winRate => games == 0 ? 0 : (wins / games) * 100.0;
  double get scoreRate =>
      games == 0 ? 0 : ((wins + draws * 0.5) / games) * 100.0;
  bool get isLowSample => games < 5;
}

class RatingPoint {
  const RatingPoint({
    required this.date,
    required this.rating,
    required this.speed,
    required this.result,
  });
  final DateTime date;
  final int rating;
  final String speed;
  final String result;
}

class PeriodComparison {
  const PeriodComparison({
    required this.label,
    required this.currentGames,
    required this.currentWinRate,
    required this.previousGames,
    required this.previousWinRate,
  });
  final String label;
  final int currentGames;
  final double currentWinRate;
  final int previousGames;
  final double previousWinRate;

  double? get deltaWinRate => (currentGames >= 3 && previousGames >= 3)
      ? currentWinRate - previousWinRate
      : null;
}

class TimeManagementStats {
  const TimeManagementStats({
    required this.gamesWithClocks,
    required this.avgRemainingSeconds,
    required this.lowTimeGames,
    required this.lowTimeLossRate,
    required this.normalTimeLossRate,
  });
  final int gamesWithClocks;
  final double avgRemainingSeconds;
  final int lowTimeGames;
  final double lowTimeLossRate;
  final double normalTimeLossRate;
}

class GameLengthBucket {
  const GameLengthBucket(this.label, this.count);
  final String label;
  final int count;
}

class AnalyticsSummary {
  const AnalyticsSummary({
    required this.totalGames,
    required this.wins,
    required this.draws,
    required this.losses,
    required this.analyzedCount,
    required this.avgAccuracy,
    required this.currentWinStreak,
    required this.bestWinStreak,
    required this.bestLossStreak,
    required this.recentForm,
    required this.byColor,
    required this.bySpeed,
    required this.byOpponentStrength,
    required this.openings,
    required this.whiteOpenings,
    required this.blackOpenings,
    required this.ratingSeriesBySpeed,
    required this.lengthDistribution,
    required this.weeklyComparison,
    required this.monthlyComparison,
    required this.timeManagement,
    required this.focusOpening,
  });

  final int totalGames;
  final int wins;
  final int draws;
  final int losses;
  final int analyzedCount;
  final double? avgAccuracy;
  final int currentWinStreak;
  final int bestWinStreak;
  final int bestLossStreak;
  final List<String> recentForm; // latest 10 results ('W'|'D'|'L')
  final List<SplitStats> byColor;
  final List<SplitStats> bySpeed;
  final List<SplitStats> byOpponentStrength;
  final List<SplitStats> openings;
  final List<SplitStats> whiteOpenings;
  final List<SplitStats> blackOpenings;
  final Map<String, List<RatingPoint>> ratingSeriesBySpeed;
  final List<GameLengthBucket> lengthDistribution;
  final PeriodComparison weeklyComparison;
  final PeriodComparison monthlyComparison;
  final TimeManagementStats? timeManagement;
  final SplitStats? focusOpening;

  double get winRate => totalGames == 0 ? 0 : (wins / totalGames) * 100.0;
  double get drawRate => totalGames == 0 ? 0 : (draws / totalGames) * 100.0;
  double get lossRate => totalGames == 0 ? 0 : (losses / totalGames) * 100.0;
  double get analysisCoverage =>
      totalGames == 0 ? 0 : (analyzedCount / totalGames) * 100.0;

  static AnalyticsSummary empty() => const AnalyticsSummary(
    totalGames: 0,
    wins: 0,
    draws: 0,
    losses: 0,
    analyzedCount: 0,
    avgAccuracy: null,
    currentWinStreak: 0,
    bestWinStreak: 0,
    bestLossStreak: 0,
    recentForm: [],
    byColor: [],
    bySpeed: [],
    byOpponentStrength: [],
    openings: [],
    whiteOpenings: [],
    blackOpenings: [],
    ratingSeriesBySpeed: {},
    lengthDistribution: [],
    weeklyComparison: PeriodComparison(
      label: 'Last 7 days vs prior 7',
      currentGames: 0,
      currentWinRate: 0,
      previousGames: 0,
      previousWinRate: 0,
    ),
    monthlyComparison: PeriodComparison(
      label: 'Last 30 days vs prior 30',
      currentGames: 0,
      currentWinRate: 0,
      previousGames: 0,
      previousWinRate: 0,
    ),
    timeManagement: null,
    focusOpening: null,
  );
}

/// Pure, deterministic descriptive analytics calculator over normalized games.
class AnalyticsEngine {
  AnalyticsEngine._();

  static AnalyticsSummary summarize(List<GameRecord> games, {DateTime? now}) {
    if (games.isEmpty) return AnalyticsSummary.empty();
    final sorted = List<GameRecord>.from(games)
      ..sort((a, b) => b.playedAt.compareTo(a.playedAt)); // newest first
    final refNow = now ?? DateTime.now();

    final wins = sorted.where((g) => g.result == 'win').length;
    final draws = sorted.where((g) => g.result == 'draw').length;
    final losses = sorted.length - wins - draws;
    final analyzed = sorted
        .where((g) => g.isAnalyzed && g.playerAccuracy != null)
        .toList();
    final avgAcc = analyzed.isEmpty
        ? null
        : analyzed.fold<double>(0, (s, g) => s + g.playerAccuracy!) /
              analyzed.length;

    // Streaks (chronological oldest -> newest)
    var bestWin = 0, bestLoss = 0, curWin = 0, curLoss = 0;
    for (final g in sorted.reversed) {
      if (g.result == 'win') {
        curWin += 1;
        curLoss = 0;
        bestWin = math.max(bestWin, curWin);
      } else if (g.result == 'loss') {
        curLoss += 1;
        curWin = 0;
        bestLoss = math.max(bestLoss, curLoss);
      } else {
        curWin = 0;
        curLoss = 0;
      }
    }

    final recentForm = sorted
        .take(10)
        .map((g) => g.result == 'win' ? 'W' : (g.result == 'draw' ? 'D' : 'L'))
        .toList(growable: false);

    final byColor = _group(
      sorted,
      (g) => g.playerColor == 'white' ? 'White' : 'Black',
    );
    final bySpeed = _group(sorted, (g) => _cap(g.speed));
    final byOpp = _group(sorted, (g) {
      final diff = g.ratingDiff;
      if (diff == null) return 'Unrated';
      if (diff >= 50) return 'Stronger (+50)';
      if (diff <= -50) return 'Lower (-50)';
      return 'Similar (±49)';
    });

    final openings = _group(sorted, (g) => g.openingFamily, includeEco: true);
    final whiteOpenings = _group(
      sorted.where((g) => g.playerColor == 'white').toList(),
      (g) => g.openingFamily,
      includeEco: true,
    );
    final blackOpenings = _group(
      sorted.where((g) => g.playerColor == 'black').toList(),
      (g) => g.openingFamily,
      includeEco: true,
    );

    // Focus opening: at least 5 games, not Unknown, lowest score rate
    final eligibleOpenings =
        openings.where((o) => o.label != 'Unknown' && o.games >= 5).toList()
          ..sort((a, b) => a.scoreRate.compareTo(b.scoreRate));
    final focusOpening = eligibleOpenings.isNotEmpty
        ? eligibleOpenings.first
        : openings
              .where((o) => o.label != 'Unknown' && o.games >= 3)
              .firstOrNull;

    // Rating history series (oldest -> newest)
    final ratingSeries = <String, List<RatingPoint>>{};
    for (final g in sorted.reversed) {
      final pr = g.playerRating;
      if (pr == null || !g.rated) continue;
      ratingSeries
          .putIfAbsent(g.speed, () => [])
          .add(
            RatingPoint(
              date: g.playedAt,
              rating: pr,
              speed: g.speed,
              result: g.result,
            ),
          );
    }

    // Game length distribution
    final bUnder20 = sorted
        .where((g) => g.moveCount > 0 && g.moveCount <= 20)
        .length;
    final b21_35 = sorted
        .where((g) => g.moveCount >= 21 && g.moveCount <= 35)
        .length;
    final b36_50 = sorted
        .where((g) => g.moveCount >= 36 && g.moveCount <= 50)
        .length;
    final b51Plus = sorted.where((g) => g.moveCount > 50).length;
    final lengthDist = [
      GameLengthBucket('≤20', bUnder20),
      GameLengthBucket('21–35', b21_35),
      GameLengthBucket('36–50', b36_50),
      GameLengthBucket('51+', b51Plus),
    ];

    PeriodComparison compareDays(int days, String label) {
      final cut1 = refNow.subtract(Duration(days: days));
      final cut2 = refNow.subtract(Duration(days: days * 2));
      final cur = sorted.where((g) => !g.playedAt.isBefore(cut1)).toList();
      final prev = sorted
          .where((g) => g.playedAt.isBefore(cut1) && !g.playedAt.isBefore(cut2))
          .toList();
      double wr(List<GameRecord> list) => list.isEmpty
          ? 0
          : list.where((g) => g.result == 'win').length / list.length * 100.0;
      return PeriodComparison(
        label: label,
        currentGames: cur.length,
        currentWinRate: wr(cur),
        previousGames: prev.length,
        previousWinRate: wr(prev),
      );
    }

    return AnalyticsSummary(
      totalGames: sorted.length,
      wins: wins,
      draws: draws,
      losses: losses,
      analyzedCount: analyzed.length,
      avgAccuracy: avgAcc,
      currentWinStreak: curWin,
      bestWinStreak: bestWin,
      bestLossStreak: bestLoss,
      recentForm: recentForm,
      byColor: byColor,
      bySpeed: bySpeed,
      byOpponentStrength: byOpp,
      openings: openings,
      whiteOpenings: whiteOpenings,
      blackOpenings: blackOpenings,
      ratingSeriesBySpeed: ratingSeries,
      lengthDistribution: lengthDist,
      weeklyComparison: compareDays(7, '7d vs prior 7d'),
      monthlyComparison: compareDays(30, '30d vs prior 30d'),
      timeManagement: _computeTimeStats(sorted),
      focusOpening: focusOpening,
    );
  }

  static List<SplitStats> _group(
    List<GameRecord> games,
    String Function(GameRecord) keyFn, {
    bool includeEco = false,
  }) {
    final map = <String, List<GameRecord>>{};
    for (final g in games) {
      final k = keyFn(g);
      map.putIfAbsent(k, () => []).add(g);
    }
    final list = map.entries.map((e) {
      final items = e.value;
      final wins = items.where((g) => g.result == 'win').length;
      final draws = items.where((g) => g.result == 'draw').length;
      final losses = items.length - wins - draws;
      final diffs = items.map((g) => g.ratingDiff).whereType<int>().toList();
      final avgDiff = diffs.isEmpty
          ? null
          : diffs.reduce((a, b) => a + b) / diffs.length;
      final accs = items
          .map((g) => g.playerAccuracy)
          .whereType<double>()
          .toList();
      final avgAcc = accs.isEmpty
          ? null
          : accs.reduce((a, b) => a + b) / accs.length;
      final eco = includeEco
          ? items.map((g) => g.eco).whereType<String>().firstOrNull
          : null;
      return SplitStats(
        label: e.key,
        games: items.length,
        wins: wins,
        draws: draws,
        losses: losses,
        eco: eco,
        avgRatingDiff: avgDiff,
        avgAccuracy: avgAcc,
      );
    }).toList();
    list.sort(
      (a, b) => b.games.compareTo(a.games) != 0
          ? b.games.compareTo(a.games)
          : a.label.compareTo(b.label),
    );
    return list;
  }

  static TimeManagementStats? _computeTimeStats(List<GameRecord> games) {
    final remaining = <double>[];
    var lowTotal = 0, lowLoss = 0, normTotal = 0, normLoss = 0;

    for (final g in games) {
      final cj = g.clocksJson;
      if (cj == null || cj.isEmpty) continue;
      try {
        final list = (jsonDecode(cj) as List)
            .whereType<num>()
            .map((n) => n.toDouble())
            .toList();
        if (list.length < 6) continue;
        final playerClocks = <double>[];
        for (
          var i = (g.playerColor == 'white' ? 0 : 1);
          i < list.length;
          i += 2
        ) {
          playerClocks.add(list[i]);
        }
        if (playerClocks.isEmpty) continue;
        final finalClock = playerClocks.last;
        final initialClock = playerClocks.first > 0
            ? playerClocks.first
            : 180.0;
        remaining.add(finalClock);
        if (finalClock <= math.max(15.0, initialClock * 0.10)) {
          lowTotal += 1;
          if (g.result == 'loss') lowLoss += 1;
        } else {
          normTotal += 1;
          if (g.result == 'loss') normLoss += 1;
        }
      } catch (_) {
        continue;
      }
    }

    if (remaining.length < 3) return null;
    final avgRem = remaining.reduce((a, b) => a + b) / remaining.length;
    return TimeManagementStats(
      gamesWithClocks: remaining.length,
      avgRemainingSeconds: avgRem,
      lowTimeGames: lowTotal,
      lowTimeLossRate: lowTotal == 0 ? 0 : (lowLoss / lowTotal) * 100.0,
      normalTimeLossRate: normTotal == 0 ? 0 : (normLoss / normTotal) * 100.0,
    );
  }

  static String _cap(String s) =>
      s.isEmpty ? 'Unknown' : '${s[0].toUpperCase()}${s.substring(1)}';
}
