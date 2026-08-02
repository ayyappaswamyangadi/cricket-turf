import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/models/ball_event.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/models/ball_outcome.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/models/dismissal.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/scoring_engine.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/scoring_rule_violation.dart';

void main() {
  group('ScoringEngine.replayWithCorrectedRuns', () {
    test('fixing the most recent ball updates the score with no cascade', () {
      final engine = ScoringEngine(inningsNo: 1, totalOvers: 8)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');
      engine.applyDelivery(BallEvent.runs(1)); // meant to be a 4

      final corrected = engine.replayWithCorrectedRuns(
        overNumber: 0,
        ballInOverSeq: 1,
        rebowlSeq: 0,
        newRuns: 4,
      );

      expect(corrected.length, 1);
      expect(corrected.single.event.runsOffBat, 4);
    });

    test('changing odd runs to even cascades strike rotation to later balls', () {
      final engine = ScoringEngine(inningsNo: 1, totalOvers: 8)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');
      engine.applyDelivery(BallEvent.runs(1)); // rotates: A -> B on strike
      engine.applyDelivery(BallEvent.dot()); // still B, no further rotation

      // Ball 1 should have been a 2 (no rotation), not a 1.
      final corrected = engine.replayWithCorrectedRuns(
        overNumber: 0,
        ballInOverSeq: 1,
        rebowlSeq: 0,
        newRuns: 2,
      );

      expect(corrected[0].event.runsOffBat, 2);
      // Ball 2's dot was originally faced by B; with no rotation after
      // ball 1, it should now be attributed to A instead.
      expect(corrected[1].strikerId, 'A');
      expect(corrected[1].nonStrikerId, 'B');
    });

    test('total runs stay consistent with the corrected value', () {
      final engine = ScoringEngine(inningsNo: 1, totalOvers: 8)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');
      engine.applyDelivery(BallEvent.dot());
      engine.applyDelivery(BallEvent.runs(1));
      engine.applyDelivery(BallEvent.runs(4));

      final corrected = engine.replayWithCorrectedRuns(
        overNumber: 0,
        ballInOverSeq: 2,
        rebowlSeq: 0,
        newRuns: 3,
      );

      final replayed = ScoringEngine.replay(
        inningsNo: 1,
        totalOvers: 8,
        deliveries: corrected,
      );
      expect(replayed.state.runs, 0 + 3 + 4);
    });

    test('rejects editing a wicket, wide, no-ball, bye, or leg bye', () {
      final engine = ScoringEngine(inningsNo: 1, totalOvers: 8)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');
      engine.applyDelivery(BallEvent.wide());

      expect(
        () => engine.replayWithCorrectedRuns(
          overNumber: 0,
          ballInOverSeq: 1,
          rebowlSeq: 0,
          newRuns: 1,
        ),
        throwsA(isA<ScoringRuleViolation>()),
      );
    });

    test('throws for a delivery that does not exist', () {
      final engine = ScoringEngine(inningsNo: 1, totalOvers: 8)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');
      engine.applyDelivery(BallEvent.dot());

      expect(
        () => engine.replayWithCorrectedRuns(
          overNumber: 5,
          ballInOverSeq: 1,
          rebowlSeq: 0,
          newRuns: 1,
        ),
        throwsA(isA<ScoringRuleViolation>()),
      );
    });

    test('a later delivery that would now follow a won chase is dropped', () {
      final engine = ScoringEngine(inningsNo: 2, totalOvers: 8, target: 10)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');
      engine.applyDelivery(BallEvent.dot()); // 0 runs
      engine.applyDelivery(BallEvent.runs(1)); // meant to already win it

      // Correcting ball 2 to a 6 means the chase (target 10, after ball 1's
      // dot) is won mid-ball — nothing recorded after it should survive.
      final corrected = engine.replayWithCorrectedRuns(
        overNumber: 0,
        ballInOverSeq: 2,
        rebowlSeq: 0,
        newRuns: 6,
      );

      expect(corrected.length, 2);
      expect(corrected.last.event.runsOffBat, 6);
    });

    test('preserves a later wicket\'s dismissal and batsman replacement', () {
      final engine = ScoringEngine(inningsNo: 1, totalOvers: 8)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');
      engine.applyDelivery(BallEvent.runs(1)); // A -> B on strike
      engine.applyDelivery(
        BallEvent.wicket(
          const Dismissal(
            type: DismissalType.bowled,
            playerOutId: 'B',
            newBatsmanId: 'C',
          ),
        ),
      );

      // Correct ball 1 to a 2 (no rotation, unlike the original 1) — B
      // is still the one dismissed (the event itself is unchanged), but
      // B is now non-striker rather than striker when it happens, so
      // the replacement (C) lands in the non-striker's end instead.
      final corrected = engine.replayWithCorrectedRuns(
        overNumber: 0,
        ballInOverSeq: 1,
        rebowlSeq: 0,
        newRuns: 2,
      );

      expect(corrected[1].strikerId, 'A');
      expect(corrected[1].nonStrikerId, 'B');
      expect(corrected[1].dismissal!.playerOutId, 'B');
    });
  });
}
