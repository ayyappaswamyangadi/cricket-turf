import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/models/ball_event.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/models/ball_outcome.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/models/dismissal.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/scoring_engine.dart';

/// Dedicated coverage for the custom no-ball rule (deliberate deviation
/// from standard cricket, per explicit product requirement):
///
///   "No extra run is awarded automatically. Ball must be bowled again.
///    Umpire manually records any runs scored on the rebowled delivery."
///
/// This is the highest-risk custom behavior in the whole app — if this
/// file ever needs to change to make it award the standard 1-run extra,
/// that should be a deliberate, visible product decision, not an
/// accidental "fix" toward standard cricket rules.
void main() {
  group('custom no-ball rule', () {
    test('a lone no-ball contributes zero runs and does not advance the over', () {
      final engine = ScoringEngine(inningsNo: 1, totalOvers: 8)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');

      final result = engine.applyDelivery(BallEvent.noBall());

      expect(engine.state.runs, 0);
      expect(engine.state.legalBallsBowled, 0);
      expect(engine.state.extras.noBalls, 0);
      expect(result.delivery.isLegalDelivery, isFalse);
      expect(result.delivery.overBallLabel, '0.1');
    });

    test('the rebowl after a no-ball is scored completely normally', () {
      final engine = ScoringEngine(inningsNo: 1, totalOvers: 8)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');

      engine.applyDelivery(BallEvent.noBall());
      final rebowl = engine.applyDelivery(BallEvent.runs(6));

      expect(engine.state.runs, 6); // no-ball itself contributed nothing
      expect(engine.state.legalBallsBowled, 1); // only the rebowl counts
      expect(rebowl.delivery.overBallLabel, '0.1'); // same slot as the no-ball
      expect(rebowl.delivery.rebowlSeq, 1);
      expect(rebowl.delivery.isLegalDelivery, isTrue);
    });

    test('a no-ball can itself be re-bowled multiple times in a row', () {
      final engine = ScoringEngine(inningsNo: 1, totalOvers: 8)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');

      engine.applyDelivery(BallEvent.noBall());
      engine.applyDelivery(BallEvent.noBall());
      final finalBall = engine.applyDelivery(BallEvent.dot());

      expect(engine.state.runs, 0);
      expect(engine.state.legalBallsBowled, 1);
      expect(finalBall.delivery.rebowlSeq, 2);
      expect(engine.state.deliveries.length, 3);
    });

    test('the rebowl after a no-ball can itself be a wicket', () {
      final engine = ScoringEngine(inningsNo: 1, totalOvers: 8)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');

      engine.applyDelivery(BallEvent.noBall());
      final wicketResult = engine.applyDelivery(
        BallEvent.wicket(
          const Dismissal(
            type: DismissalType.bowled,
            playerOutId: 'A',
            newBatsmanId: 'C',
          ),
        ),
      );

      expect(engine.state.wickets, 1);
      expect(engine.state.legalBallsBowled, 1);
      expect(wicketResult.delivery.isLegalDelivery, isTrue);
      expect(engine.currentNonStrikerId, 'B');
      expect(engine.currentStrikerId, 'C');
    });

    test('a wide is distinct from a no-ball: it awards exactly 1 run immediately', () {
      final engine = ScoringEngine(inningsNo: 1, totalOvers: 8)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');

      engine.applyDelivery(BallEvent.wide());

      expect(engine.state.runs, 1);
      expect(engine.state.extras.wides, 1);
      expect(engine.state.legalBallsBowled, 0);
    });
  });
}
