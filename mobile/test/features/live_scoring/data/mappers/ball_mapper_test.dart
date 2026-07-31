import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/live_scoring/data/mappers/ball_mapper.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/models/ball_event.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/models/ball_outcome.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/models/dismissal.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/models/recorded_delivery.dart';

RecordedDelivery _delivery(BallEvent event, {int rebowlSeq = 0}) {
  return RecordedDelivery(
    overNumber: 0,
    ballInOverSeq: 4,
    rebowlSeq: rebowlSeq,
    displaySequence: 3,
    strikerId: 'A',
    nonStrikerId: 'B',
    bowlerId: 'X',
    event: event,
  );
}

void main() {
  group('BallMapper round-trip', () {
    test('a normal runs delivery survives toMap/fromMap', () {
      final original = _delivery(BallEvent.runs(4));
      final map = BallMapper.toMap(
        delivery: original,
        matchId: 'm1',
        inningsId: 'm1_1',
        recordedBy: 'umpire1',
      );

      expect(map['outcome'], 'runs');
      expect(map['isLegalDelivery'], isTrue);
      expect(map['totalRuns'], 4);

      final restored = BallMapper.fromMap(map);
      expect(restored.outcome, BallOutcome.runs);
      expect(restored.event.runsOffBat, 4);
      expect(restored.totalRuns, 4);
      expect(restored.overBallLabel, original.overBallLabel);
    });

    test('a no-ball maps to wire outcome "no_ball" with zero total runs', () {
      final original = _delivery(BallEvent.noBall());
      final map = BallMapper.toMap(
        delivery: original,
        matchId: 'm1',
        inningsId: 'm1_1',
        recordedBy: 'umpire1',
      );
      expect(map['outcome'], 'no_ball');
      expect(map['totalRuns'], 0);
      expect(map['isLegalDelivery'], isFalse);

      final restored = BallMapper.fromMap(map);
      expect(restored.outcome, BallOutcome.noBall);
      expect(restored.totalRuns, 0);
    });

    test('a wide maps to wire outcome "wide" with 1 extra run', () {
      final map = BallMapper.toMap(
        delivery: _delivery(BallEvent.wide()),
        matchId: 'm1',
        inningsId: 'm1_1',
        recordedBy: 'umpire1',
      );
      expect(map['outcome'], 'wide');
      expect(map['extraRuns'], 1);
      expect(map['totalRuns'], 1);
    });

    test('a wicket with dismissal survives round-trip including fielder/newBatsman', () {
      const dismissal = Dismissal(
        type: DismissalType.caught,
        playerOutId: 'A',
        fielderId: 'F',
        newBatsmanId: 'C',
      );
      final map = BallMapper.toMap(
        delivery: _delivery(BallEvent.wicket(dismissal, runsOffBat: 1)),
        matchId: 'm1',
        inningsId: 'm1_1',
        recordedBy: 'umpire1',
      );
      expect(map['dismissal'], {
        'type': 'caught',
        'playerOutId': 'A',
        'fielderId': 'F',
        'newBatsmanId': 'C',
      });

      final restored = BallMapper.fromMap(map);
      expect(restored.dismissal?.type, DismissalType.caught);
      expect(restored.dismissal?.fielderId, 'F');
      expect(restored.dismissal?.newBatsmanId, 'C');
      expect(restored.event.runsOffBat, 1);
    });

    test('a run-out with no fielder recorded still round-trips (fielderId null)', () {
      const dismissal = Dismissal(
        type: DismissalType.runOut,
        playerOutId: 'B',
        newBatsmanId: 'D',
      );
      final map = BallMapper.toMap(
        delivery: _delivery(BallEvent.wicket(dismissal)),
        matchId: 'm1',
        inningsId: 'm1_1',
        recordedBy: 'umpire1',
      );
      final restored = BallMapper.fromMap(map);
      expect(restored.dismissal?.fielderId, isNull);
      expect(restored.dismissal?.type, DismissalType.runOut);
    });
  });
}
