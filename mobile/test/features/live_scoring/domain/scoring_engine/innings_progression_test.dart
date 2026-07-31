import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/models/ball_event.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/models/ball_outcome.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/models/dismissal.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/scoring_engine.dart';

void main() {
  group('second-innings chase progression', () {
    test('computes target, required runs, required run rate, balls remaining', () {
      final engine = ScoringEngine(inningsNo: 2, totalOvers: 5, target: 30)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');

      engine.applyDelivery(BallEvent.runs(4));
      engine.applyDelivery(BallEvent.dot());

      final state = engine.state;
      expect(state.target, 30);
      expect(state.requiredRuns, 26);
      expect(state.ballsRemaining, 5 * 6 - 2);
      expect(state.requiredRunRate, closeTo(26 / ((5 * 6 - 2) / 6), 0.0001));
    });

    test('innings completes mid-over the instant the chase target is reached', () {
      final engine = ScoringEngine(inningsNo: 2, totalOvers: 5, target: 10)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');

      engine.applyDelivery(BallEvent.runs(4));
      engine.applyDelivery(BallEvent.runs(4));
      final winningBall = engine.applyDelivery(BallEvent.runs(2));

      expect(engine.state.runs, 10);
      expect(winningBall.inningsCompleted, isTrue);
      // Only 3 legal balls bowled — the chase ended mid-over, not at over's end.
      expect(engine.state.legalBallsBowled, 3);
    });

    test('innings completes when all overs are bowled without reaching target', () {
      final engine = ScoringEngine(inningsNo: 2, totalOvers: 1, target: 100)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');

      var lastResult = engine.applyDelivery(BallEvent.dot());
      for (var i = 0; i < 5; i++) {
        lastResult = engine.applyDelivery(BallEvent.dot());
      }

      expect(lastResult.inningsCompleted, isTrue);
      expect(engine.state.requiredRuns, 100);
    });

    test('innings completes when all 10 wickets fall', () {
      final players = List.generate(11, (i) => 'p$i');
      final engine = ScoringEngine(inningsNo: 1, totalOvers: 20)
        ..setOpeners(strikerId: players[0], nonStrikerId: players[1])
        ..setBowler('bowler');

      var nextBatsmanIndex = 2;
      engine.setBowler('bowler');
      var result = engine.applyDelivery(BallEvent.dot());
      for (var wicket = 1; wicket <= 10; wicket++) {
        final outPlayer = engine.currentStrikerId!;
        final isLastWicket = wicket == 10;
        // A new over needs a bowler reselected — harmless to call this
        // every delivery even when the over hasn't just changed.
        engine.setBowler('bowler');
        result = engine.applyDelivery(
          BallEvent.wicket(
            Dismissal(
              type: DismissalType.bowled,
              playerOutId: outPlayer,
              // No batsmen are left after the 10th wicket — the innings
              // ends immediately regardless (state.isAllOut), so no
              // replacement is required.
              newBatsmanId: isLastWicket ? null : players[nextBatsmanIndex++],
            ),
          ),
        );
      }

      expect(engine.state.wickets, 10);
      expect(engine.state.isAllOut, isTrue);
      expect(result.inningsCompleted, isTrue);
    });
  });

  group('run rate calculation edge cases', () {
    test('current run rate is 0 before any legal ball is bowled', () {
      final engine = ScoringEngine(inningsNo: 1, totalOvers: 20)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');
      engine.applyDelivery(BallEvent.wide());
      expect(engine.state.currentRunRate, 0);
    });

    test('required run rate is 0 once the chase is already won', () {
      final engine = ScoringEngine(inningsNo: 2, totalOvers: 5, target: 5)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');
      engine.applyDelivery(BallEvent.runs(6));
      expect(engine.state.requiredRunRate, 0);
    });

    test('run rate reflects fractional overs correctly', () {
      final engine = ScoringEngine(inningsNo: 1, totalOvers: 20)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');
      engine.applyDelivery(BallEvent.runs(6));
      engine.applyDelivery(BallEvent.runs(6));
      engine.applyDelivery(BallEvent.runs(6));
      // 18 runs off 3 legal balls -> run rate = 18 / (3/6) = 36.0
      expect(engine.state.currentRunRate, 36.0);
    });
  });
}
