import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/models/ball_event.dart';
import 'package:mobile/features/live_scoring/domain/scoring_engine/scoring_engine.dart';

void main() {
  group('run rate calculations', () {
    test('current run rate with zero balls bowled does not divide by zero', () {
      final engine = ScoringEngine(inningsNo: 1, totalOvers: 20)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');
      expect(engine.state.currentRunRate, 0);
    });

    test('required run rate is null in the first innings (no target)', () {
      final engine = ScoringEngine(inningsNo: 1, totalOvers: 20)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');
      engine.applyDelivery(BallEvent.runs(4));
      expect(engine.state.target, isNull);
      expect(engine.state.requiredRunRate, isNull);
      expect(engine.state.requiredRuns, isNull);
      expect(engine.state.ballsRemaining, isNull);
    });

    test('required run rate clamps balls remaining to zero if overs are exceeded', () {
      final engine = ScoringEngine(inningsNo: 2, totalOvers: 1, target: 50)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');
      for (var i = 0; i < 6; i++) {
        engine.applyDelivery(BallEvent.dot());
      }
      expect(engine.state.ballsRemaining, 0);
      expect(engine.state.requiredRunRate, 0);
    });

    test('current run rate accounts for extras', () {
      final engine = ScoringEngine(inningsNo: 1, totalOvers: 20)
        ..setOpeners(strikerId: 'A', nonStrikerId: 'B')
        ..setBowler('X');
      engine.applyDelivery(BallEvent.wide()); // +1 run, 0 legal balls
      engine.applyDelivery(BallEvent.dot()); // 1 legal ball
      // 1 run off 1 legal ball -> run rate = 1 / (1/6) = 6.0
      expect(engine.state.currentRunRate, 6.0);
    });
  });
}
