import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/models/ball_event.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/models/ball_outcome.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/models/dismissal.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/models/recorded_delivery.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/scoring_engine.dart';
import 'package:mobile/features/scoreboard/domain/scorecard_calculator.dart';

void main() {
  group('ScorecardCalculator', () {
    // Reproduces the same spec-example over used in scoring_engine_test.dart:
    // 0.1 1 Run, 0.2 Dot, 0.3 Four, 0.4 Wide, 0.4 Six [rebowled], 0.5
    // Wicket (B bowled by X), 0.6 Two — single bowler X for the whole over.
    late List<RecordedDelivery> deliveries;

    setUp(() {
      final engine = ScoringEngine(inningsNo: 1, totalOvers: 8)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');
      engine.applyDelivery(BallEvent.runs(1));
      engine.applyDelivery(BallEvent.dot());
      engine.applyDelivery(BallEvent.runs(4));
      engine.applyDelivery(BallEvent.wide());
      engine.applyDelivery(BallEvent.runs(6));
      engine.applyDelivery(
        BallEvent.wicket(
          const Dismissal(
            type: DismissalType.bowled,
            playerOutId: 'B',
            newBatsmanId: 'C',
          ),
        ),
      );
      engine.applyDelivery(BallEvent.runs(2));
      deliveries = engine.state.deliveries;
    });

    test('batting scorecard lists batters in order of appearance with correct figures', () {
      final scorecard = ScorecardCalculator.battingScorecard(deliveries);
      expect(scorecard.map((e) => e.playerId).toList(), ['A', 'B', 'C']);

      final a = scorecard.firstWhere((e) => e.playerId == 'A');
      expect(a.runs, 1);
      expect(a.ballsFaced, 1);
      expect(a.isOut, isFalse);

      final b = scorecard.firstWhere((e) => e.playerId == 'B');
      expect(b.runs, 10); // 0 + 4 + 6 + 0(wicket ball)
      expect(b.ballsFaced, 4); // dot, four, rebowled six, wicket ball
      expect(b.fours, 1);
      expect(b.sixes, 1);
      expect(b.isOut, isTrue);
      expect(b.dismissalType, DismissalType.bowled);
      expect(b.dismissalBowlerId, 'X');

      final c = scorecard.firstWhere((e) => e.playerId == 'C');
      expect(c.runs, 2);
      expect(c.ballsFaced, 1);
      expect(c.isOut, isFalse);
    });

    test('a wide is never credited as a ball faced or runs off the bat', () {
      final scorecard = ScorecardCalculator.battingScorecard(deliveries);
      final totalBallsFaced = scorecard.fold(0, (sum, e) => sum + e.ballsFaced);
      expect(totalBallsFaced, 6); // legal balls only, matching over completion
    });

    test('bowling figures charge the wide to the bowler despite it being illegal', () {
      final figures = ScorecardCalculator.bowlingFigures(deliveries);
      final x = figures.single;
      expect(x.playerId, 'X');
      expect(x.ballsBowled, 6); // wide doesn't count as a legal ball
      expect(x.runsConceded, 14); // 1+0+4+1(wide)+6+0+2 — wide's run IS charged
      expect(x.wickets, 1);
      expect(x.economy, 14 / (6 / 6));
    });

    test('byes and leg byes are not charged to the bowler', () {
      final engine = ScoringEngine(inningsNo: 1, totalOvers: 8)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');
      engine.applyDelivery(BallEvent.bye(4));
      engine.applyDelivery(BallEvent.legBye(2));

      final figures = ScorecardCalculator.bowlingFigures(
        engine.state.deliveries,
      );
      expect(figures.single.runsConceded, 0);
      expect(figures.single.ballsBowled, 2); // byes/leg-byes ARE legal deliveries
    });

    test('fall of wickets records the single dismissal at the correct score/over', () {
      final fow = ScorecardCalculator.fallOfWickets(deliveries);
      expect(fow.single.wicketNumber, 1);
      expect(fow.single.playerOutId, 'B');
      expect(fow.single.teamRunsAtFall, 12); // 1+0+4+1(wide)+6 before the wicket ball
      expect(fow.single.overLabel, '0.5');
    });

    test('worm graph starts at the origin and adds a point per completed over', () {
      final points = ScorecardCalculator.wormGraphPoints(deliveries);
      expect(points.first, (0, 0));
      expect(points.last, (1, 14)); // over 0 completed at 14 runs
      expect(points.length, 2);
    });
  });
}
