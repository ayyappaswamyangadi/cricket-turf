import 'package:meta/meta.dart';

/// Career-cumulative aggregates — maintained exclusively by Cloud Functions
/// (see firebase/functions/src/lib/playerStats.ts). The client only ever
/// reads this; there is no client-side write path for any of these fields
/// (enforced by firestore.rules).
@immutable
class PlayerStats {
  const PlayerStats({
    this.totalMatches = 0,
    this.matchesWon = 0,
    this.matchesLost = 0,
    this.runs = 0,
    this.ballsFaced = 0,
    this.strikeRate = 0,
    this.fours = 0,
    this.sixes = 0,
    this.ducks = 0,
    this.highestScore = 0,
    this.wickets = 0,
    this.ballsBowled = 0,
    this.runsConceded = 0,
    this.economy = 0,
    this.catches = 0,
    this.runOuts = 0,
    this.playerOfMatchCount = 0,
  });

  final int totalMatches;
  final int matchesWon;
  final int matchesLost;
  final int runs;
  final int ballsFaced;
  final double strikeRate;
  final int fours;
  final int sixes;
  final int ducks;
  final int highestScore;
  final int wickets;
  final int ballsBowled;
  final int runsConceded;
  final double economy;
  final int catches;
  final int runOuts;
  final int playerOfMatchCount;

  int get oversBowled => ballsBowled ~/ 6;
  int get ballsIntoOver => ballsBowled % 6;
  String get oversDisplay => '$oversBowled.$ballsIntoOver';

  double get winPercentage =>
      totalMatches == 0 ? 0 : (matchesWon * 100) / totalMatches;

  factory PlayerStats.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const PlayerStats();
    return PlayerStats(
      totalMatches: (map['totalMatches'] as num?)?.toInt() ?? 0,
      matchesWon: (map['matchesWon'] as num?)?.toInt() ?? 0,
      matchesLost: (map['matchesLost'] as num?)?.toInt() ?? 0,
      runs: (map['runs'] as num?)?.toInt() ?? 0,
      ballsFaced: (map['ballsFaced'] as num?)?.toInt() ?? 0,
      strikeRate: (map['strikeRate'] as num?)?.toDouble() ?? 0,
      fours: (map['fours'] as num?)?.toInt() ?? 0,
      sixes: (map['sixes'] as num?)?.toInt() ?? 0,
      ducks: (map['ducks'] as num?)?.toInt() ?? 0,
      highestScore: (map['highestScore'] as num?)?.toInt() ?? 0,
      wickets: (map['wickets'] as num?)?.toInt() ?? 0,
      ballsBowled: (map['ballsBowled'] as num?)?.toInt() ?? 0,
      runsConceded: (map['runsConceded'] as num?)?.toInt() ?? 0,
      economy: (map['economy'] as num?)?.toDouble() ?? 0,
      catches: (map['catches'] as num?)?.toInt() ?? 0,
      runOuts: (map['runOuts'] as num?)?.toInt() ?? 0,
      playerOfMatchCount: (map['playerOfMatchCount'] as num?)?.toInt() ?? 0,
    );
  }
}
