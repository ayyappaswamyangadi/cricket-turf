import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/models/ball_event.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/scoring_engine.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/scoring_rule_violation.dart';

void main() {
  group('over completion', () {
    test('6 legal dot balls complete an over with no overCompleted before that', () {
      final engine = ScoringEngine(inningsNo: 1, totalOvers: 8)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');

      for (var i = 0; i < 5; i++) {
        final r = engine.applyDelivery(BallEvent.dot());
        expect(r.overCompleted, isNull);
      }
      final last = engine.applyDelivery(BallEvent.dot());
      expect(last.overCompleted, isNotNull);
      expect(last.overCompleted!.overNumber, 0);
    });

    test('a mix of wides/no-balls and legal balls still needs exactly 6 legal balls', () {
      final engine = ScoringEngine(inningsNo: 1, totalOvers: 8)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');

      engine.applyDelivery(BallEvent.wide());
      engine.applyDelivery(BallEvent.noBall());
      for (var i = 0; i < 5; i++) {
        engine.applyDelivery(BallEvent.dot());
      }
      expect(engine.state.overs.single.isComplete, isFalse);
      final result = engine.applyDelivery(BallEvent.dot());
      expect(result.overCompleted, isNotNull);
      expect(engine.state.overs.single.deliveries.length, 8); // incl. wide+no-ball
    });

    test('a new bowler must be set before the next over can start', () {
      final engine = ScoringEngine(inningsNo: 1, totalOvers: 8)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');
      for (var i = 0; i < 6; i++) {
        engine.applyDelivery(BallEvent.dot());
      }
      expect(engine.currentBowlerId, isNull);
      expect(
        () => engine.applyDelivery(BallEvent.dot()),
        throwsA(isA<ScoringRuleViolation>()),
      );

      engine.setBowler('Y');
      final r = engine.applyDelivery(BallEvent.dot());
      expect(r.delivery.overNumber, 1);
      expect(r.delivery.bowlerId, 'Y');
    });
  });
}
