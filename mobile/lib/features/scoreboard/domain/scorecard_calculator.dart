import '../../live_scoring/domain/scoring_engine/models/ball_outcome.dart';
import '../../live_scoring/domain/scoring_engine/models/fall_of_wicket.dart';
import '../../live_scoring/domain/scoring_engine/models/recorded_delivery.dart';
import 'entities/batting_entry.dart';
import 'entities/bowling_entry.dart';

/// Pure functions deriving batting/bowling scorecards from an innings'
/// ordered delivery log. Kept Flutter-free (like the scoring engine and
/// ball mapper) so the arithmetic is unit-testable without a widget or a
/// live Firestore connection — the scoreboard screen just resolves player
/// names on top of this.
class ScorecardCalculator {
  const ScorecardCalculator._();

  /// Batting order = order each player first appears as striker or
  /// non-striker across the innings (matches how a real scorecard lists
  /// batters in the order they came to the crease).
  static List<BattingEntry> battingScorecard(List<RecordedDelivery> deliveries) {
    final order = <String>[];
    final runs = <String, int>{};
    final ballsFaced = <String, int>{};
    final fours = <String, int>{};
    final sixes = <String, int>{};
    final dismissals = <String, RecordedDelivery>{};

    void ensureSeen(String playerId) {
      if (!order.contains(playerId)) order.add(playerId);
    }

    for (final d in deliveries) {
      ensureSeen(d.strikerId);
      ensureSeen(d.nonStrikerId);

      if (d.isLegalDelivery) {
        ballsFaced[d.strikerId] = (ballsFaced[d.strikerId] ?? 0) + 1;
        runs[d.strikerId] = (runs[d.strikerId] ?? 0) + d.event.runsOffBat;
        if (d.event.runsOffBat == 4) fours[d.strikerId] = (fours[d.strikerId] ?? 0) + 1;
        if (d.event.runsOffBat == 6) sixes[d.strikerId] = (sixes[d.strikerId] ?? 0) + 1;
      }

      final dismissal = d.dismissal;
      if (dismissal != null) {
        dismissals[dismissal.playerOutId] = d;
      }
    }

    return order.map((playerId) {
      final dismissalBall = dismissals[playerId];
      return BattingEntry(
        playerId: playerId,
        runs: runs[playerId] ?? 0,
        ballsFaced: ballsFaced[playerId] ?? 0,
        fours: fours[playerId] ?? 0,
        sixes: sixes[playerId] ?? 0,
        isOut: dismissalBall != null,
        dismissalType: dismissalBall?.dismissal?.type,
        dismissalBowlerId: dismissalBall?.bowlerId,
        dismissalFielderId: dismissalBall?.dismissal?.fielderId,
      );
    }).toList();
  }

  /// Bowling order = order each bowler first appears.
  static List<BowlingEntry> bowlingFigures(List<RecordedDelivery> deliveries) {
    final order = <String>[];
    final ballsBowled = <String, int>{};
    final runsConceded = <String, int>{};
    final wickets = <String, int>{};

    for (final d in deliveries) {
      if (!order.contains(d.bowlerId)) order.add(d.bowlerId);

      if (d.isLegalDelivery) {
        ballsBowled[d.bowlerId] = (ballsBowled[d.bowlerId] ?? 0) + 1;
      }

      // Runs conceded charges the bowler for everything except byes/leg
      // byes (fielding/keeping extras, not the bowler's fault) — and,
      // unlike ballsBowled, a wide's run DOES count here even though the
      // delivery itself is illegal and doesn't consume a legal ball.
      if (d.outcome != BallOutcome.bye && d.outcome != BallOutcome.legBye) {
        runsConceded[d.bowlerId] = (runsConceded[d.bowlerId] ?? 0) + d.totalRuns;
      }

      final dismissal = d.dismissal;
      if (dismissal != null &&
          dismissal.type != DismissalType.runOut &&
          dismissal.type != DismissalType.retiredHurt) {
        wickets[d.bowlerId] = (wickets[d.bowlerId] ?? 0) + 1;
      }
    }

    return order
        .map(
          (bowlerId) => BowlingEntry(
            playerId: bowlerId,
            ballsBowled: ballsBowled[bowlerId] ?? 0,
            runsConceded: runsConceded[bowlerId] ?? 0,
            wickets: wickets[bowlerId] ?? 0,
          ),
        )
        .toList();
  }

  /// Fall-of-wickets list, in the order wickets fell.
  static List<FallOfWicket> fallOfWickets(List<RecordedDelivery> deliveries) {
    var runs = 0;
    var wicketNumber = 0;
    final result = <FallOfWicket>[];
    for (final d in deliveries) {
      runs += d.totalRuns;
      if (d.dismissal != null) {
        wicketNumber += 1;
        result.add(
          FallOfWicket(
            wicketNumber: wicketNumber,
            teamRunsAtFall: runs,
            playerOutId: d.dismissal!.playerOutId,
            overNumber: d.overNumber,
            ballInOverSeq: d.ballInOverSeq,
          ),
        );
      }
    }
    return result;
  }

  /// Cumulative runs after each over — the worm-graph series. Includes a
  /// leading (0, 0) point so the graph starts at the origin.
  static List<(int over, int cumulativeRuns)> wormGraphPoints(
    List<RecordedDelivery> deliveries,
  ) {
    final points = <(int, int)>[(0, 0)];
    var runs = 0;
    for (final d in deliveries) {
      runs += d.totalRuns;
      if (d.isLegalDelivery && d.ballInOverSeq == 6) {
        points.add((d.overNumber + 1, runs));
      }
    }
    return points;
  }
}
