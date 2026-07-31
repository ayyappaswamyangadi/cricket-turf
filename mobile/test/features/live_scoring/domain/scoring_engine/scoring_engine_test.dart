import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/models/ball_event.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/models/ball_outcome.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/models/dismissal.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/scoring_engine.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/scoring_rule_violation.dart';

void main() {
  group('ScoringEngine — spec example timeline', () {
    // Reproduces the product spec's own worked example verbatim:
    // "0.1 1 Run, 0.2 Dot, 0.3 Four, 0.4 Wide, 0.4 Six [rebowled],
    //  0.5 Wicket, 0.6 Two"
    test('produces exactly the spec-quoted over', () {
      final engine = ScoringEngine(inningsNo: 1, totalOvers: 8)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');

      engine.applyDelivery(BallEvent.runs(1)); // 0.1
      engine.applyDelivery(BallEvent.dot()); // 0.2
      engine.applyDelivery(BallEvent.runs(4)); // 0.3
      engine.applyDelivery(BallEvent.wide()); // 0.4 wide
      engine.applyDelivery(BallEvent.runs(6)); // 0.4 rebowled — six
      engine.applyDelivery(
        BallEvent.wicket(
          const Dismissal(
            type: DismissalType.bowled,
            playerOutId: 'B',
            newBatsmanId: 'C',
          ),
        ),
      ); // 0.5 wicket
      final lastResult = engine.applyDelivery(BallEvent.runs(2)); // 0.6 two

      final state = engine.state;
      expect(state.runs, 14); // 1+0+4+1(wide)+6+0+2
      expect(state.wickets, 1);
      expect(state.legalBallsBowled, 6);
      expect(state.extras.wides, 1);
      expect(state.overDisplay, '1.0');

      final over0 = state.overs.single;
      expect(over0.deliveries.length, 7); // includes the wide
      expect(over0.legalBallCount, 6);
      expect(over0.isComplete, isTrue);

      expect(lastResult.overCompleted, isNotNull);
      expect(lastResult.overCompleted!.runs, 14);
      expect(lastResult.overCompleted!.wickets, 1);
      expect(lastResult.overCompleted!.bowlerId, 'X');
    });

    test('labels the wide and its rebowl with the same over.ball label', () {
      final engine = ScoringEngine(inningsNo: 1, totalOvers: 8)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');

      for (var i = 0; i < 3; i++) {
        engine.applyDelivery(BallEvent.dot());
      }
      engine.applyDelivery(BallEvent.wide());
      final rebowl = engine.applyDelivery(BallEvent.runs(6));

      final wideDelivery = engine.state.deliveries[3];
      expect(wideDelivery.overBallLabel, '0.4');
      expect(rebowl.delivery.overBallLabel, '0.4');
      expect(rebowl.delivery.rebowlSeq, 1);
    });

    test('rotates strike on odd runs and unconditionally at over end', () {
      final engine = ScoringEngine(inningsNo: 1, totalOvers: 8)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');

      engine.applyDelivery(BallEvent.runs(1));
      expect(engine.currentStrikerId, 'B'); // rotated

      engine.applyDelivery(BallEvent.runs(4));
      expect(engine.currentStrikerId, 'B'); // even runs, no rotation

      for (var i = 0; i < 4; i++) {
        engine.applyDelivery(BallEvent.dot());
      }
      // 6 legal balls bowled -> unconditional end-of-over rotation.
      expect(engine.currentStrikerId, 'A');
    });

    test('throws if a delivery is recorded after the innings has ended', () {
      final engine = ScoringEngine(inningsNo: 1, totalOvers: 1)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');
      for (var i = 0; i < 6; i++) {
        engine.applyDelivery(BallEvent.dot());
      }
      expect(
        () => engine.applyDelivery(BallEvent.dot()),
        throwsA(isA<Exception>()),
      );
    });

    test('ScoringEngine.replay reconstructs identical state from a delivery log', () {
      final engine = ScoringEngine(inningsNo: 1, totalOvers: 8)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');
      engine.applyDelivery(BallEvent.runs(1));
      engine.applyDelivery(BallEvent.wide());
      engine.applyDelivery(BallEvent.runs(4));

      final replayed = ScoringEngine.replay(
        inningsNo: 1,
        totalOvers: 8,
        deliveries: engine.state.deliveries,
      );

      expect(replayed.state.runs, engine.state.runs);
      expect(replayed.state.legalBallsBowled, engine.state.legalBallsBowled);
      expect(replayed.currentStrikerId, engine.currentStrikerId);
      expect(replayed.currentNonStrikerId, engine.currentNonStrikerId);
    });

    test('replaying a log that ends exactly on a completed over requires setBowler again', () {
      final engine = ScoringEngine(inningsNo: 1, totalOvers: 8)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');
      for (var i = 0; i < 6; i++) {
        engine.applyDelivery(BallEvent.dot());
      }
      expect(engine.currentBowlerId, isNull); // live path already clears it

      final replayed = ScoringEngine.replay(
        inningsNo: 1,
        totalOvers: 8,
        deliveries: engine.state.deliveries,
      );
      expect(replayed.currentBowlerId, isNull);
      expect(
        () => replayed.applyDelivery(BallEvent.dot()),
        throwsA(isA<ScoringRuleViolation>()),
      );
    });
  });
}
