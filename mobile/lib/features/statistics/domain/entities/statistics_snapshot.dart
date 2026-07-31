import 'package:meta/meta.dart';

import 'leaderboard_entry.dart';

/// Mirrors `statistics/{docId}` — entirely Cloud-Functions-maintained
/// (see firebase/functions/src/lib/statistics.ts). Overall-only fields
/// (turf leaderboards, caps, match records) are null on period docs — see
/// that file's doc comment for why period docs don't compute them.
@immutable
class StatisticsSnapshot {
  const StatisticsSnapshot({
    required this.period,
    required this.periodKey,
    required this.mostRuns,
    required this.mostWickets,
    required this.mostSixes,
    required this.mostFours,
    required this.mostWins,
    required this.mostMvp,
    required this.bestStrikeRate,
    required this.bestEconomy,
    required this.highestAverage,
    required this.mostTurfPaid,
    required this.pendingTurfAmount,
    this.orangeCapPlayerId,
    this.purpleCapPlayerId,
  });

  final String period;
  final String periodKey;
  final List<LeaderboardEntry> mostRuns;
  final List<LeaderboardEntry> mostWickets;
  final List<LeaderboardEntry> mostSixes;
  final List<LeaderboardEntry> mostFours;
  final List<LeaderboardEntry> mostWins;
  final List<LeaderboardEntry> mostMvp;
  final List<LeaderboardEntry> bestStrikeRate;
  final List<LeaderboardEntry> bestEconomy;
  final List<LeaderboardEntry> highestAverage;
  final List<LeaderboardEntry> mostTurfPaid;
  final List<LeaderboardEntry> pendingTurfAmount;
  final String? orangeCapPlayerId;
  final String? purpleCapPlayerId;

  factory StatisticsSnapshot.fromMap(Map<String, dynamic> map) {
    return StatisticsSnapshot(
      period: map['period'] as String? ?? 'overall',
      periodKey: map['periodKey'] as String? ?? 'overall',
      mostRuns: LeaderboardEntry.listFromMap(map['mostRuns']),
      mostWickets: LeaderboardEntry.listFromMap(map['mostWickets']),
      mostSixes: LeaderboardEntry.listFromMap(map['mostSixes']),
      mostFours: LeaderboardEntry.listFromMap(map['mostFours']),
      mostWins: LeaderboardEntry.listFromMap(map['mostWins']),
      mostMvp: LeaderboardEntry.listFromMap(map['mostMvp']),
      bestStrikeRate: LeaderboardEntry.listFromMap(map['bestStrikeRate']),
      bestEconomy: LeaderboardEntry.listFromMap(map['bestEconomy']),
      highestAverage: LeaderboardEntry.listFromMap(map['highestAverage']),
      mostTurfPaid: LeaderboardEntry.listFromMap(map['mostTurfPaid']),
      pendingTurfAmount: LeaderboardEntry.listFromMap(map['pendingTurfAmount']),
      orangeCapPlayerId: (map['orangeCap'] as Map?)?['playerId'] as String?,
      purpleCapPlayerId: (map['purpleCap'] as Map?)?['playerId'] as String?,
    );
  }

  static const empty = StatisticsSnapshot(
    period: 'overall',
    periodKey: 'overall',
    mostRuns: [],
    mostWickets: [],
    mostSixes: [],
    mostFours: [],
    mostWins: [],
    mostMvp: [],
    bestStrikeRate: [],
    bestEconomy: [],
    highestAverage: [],
    mostTurfPaid: [],
    pendingTurfAmount: [],
  );
}
