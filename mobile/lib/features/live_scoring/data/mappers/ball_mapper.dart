import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/scoring_engine/models/ball_event.dart';
import '../../domain/scoring_engine/models/ball_outcome.dart';
import '../../domain/scoring_engine/models/dismissal.dart';
import '../../domain/scoring_engine/models/recorded_delivery.dart';

/// Converts between the pure-Dart [RecordedDelivery]/[BallEvent] model and
/// the `balls/{ballId}` Firestore wire format (snake_case outcome/dismissal
/// values) — see shared/firestore-schema.md's `balls` section. Isolating
/// this mapping here keeps the scoring engine itself free of any
/// Firestore-shaped naming, per its own "zero Firebase imports" rule.
class BallMapper {
  const BallMapper._();

  static const _outcomeToWire = {
    BallOutcome.dot: 'dot',
    BallOutcome.runs: 'runs',
    BallOutcome.wide: 'wide',
    BallOutcome.noBall: 'no_ball',
    BallOutcome.bye: 'bye',
    BallOutcome.legBye: 'leg_bye',
    BallOutcome.wicket: 'wicket',
  };
  static final _wireToOutcome = {
    for (final entry in _outcomeToWire.entries) entry.value: entry.key,
  };

  static const _dismissalToWire = {
    DismissalType.bowled: 'bowled',
    DismissalType.caught: 'caught',
    DismissalType.lbw: 'lbw',
    DismissalType.runOut: 'run_out',
    DismissalType.stumped: 'stumped',
    DismissalType.hitWicket: 'hit_wicket',
    DismissalType.retiredHurt: 'retired_hurt',
  };
  static final _wireToDismissal = {
    for (final entry in _dismissalToWire.entries) entry.value: entry.key,
  };

  static Map<String, dynamic> toMap({
    required RecordedDelivery delivery,
    required String matchId,
    required String inningsId,
    required String recordedBy,
  }) {
    final dismissal = delivery.dismissal;
    return {
      'matchId': matchId,
      'inningsId': inningsId,
      'overNumber': delivery.overNumber,
      'ballInOverSeq': delivery.ballInOverSeq,
      'rebowlSeq': delivery.rebowlSeq,
      'displaySequence': delivery.displaySequence,
      'strikerId': delivery.strikerId,
      'nonStrikerId': delivery.nonStrikerId,
      'bowlerId': delivery.bowlerId,
      'outcome': _outcomeToWire[delivery.outcome],
      'runsOffBat': delivery.event.runsOffBat,
      'extraRuns': delivery.event.extraRuns,
      'totalRuns': delivery.totalRuns,
      'isLegalDelivery': delivery.isLegalDelivery,
      'dismissal': dismissal == null
          ? null
          : {
              'type': _dismissalToWire[dismissal.type],
              'playerOutId': dismissal.playerOutId,
              'fielderId': dismissal.fielderId,
              'newBatsmanId': dismissal.newBatsmanId,
            },
      'timestamp': FieldValue.serverTimestamp(),
      'recordedBy': recordedBy,
    };
  }

  static RecordedDelivery fromMap(Map<String, dynamic> map) {
    final outcome = _wireToOutcome[map['outcome'] as String]!;
    final dismissalMap = map['dismissal'] as Map<String, dynamic>?;
    final dismissal = dismissalMap == null
        ? null
        : Dismissal(
            type: _wireToDismissal[dismissalMap['type'] as String]!,
            playerOutId: dismissalMap['playerOutId'] as String,
            fielderId: dismissalMap['fielderId'] as String?,
            newBatsmanId: dismissalMap['newBatsmanId'] as String?,
          );

    final runsOffBat = (map['runsOffBat'] as num).toInt();
    final extraRuns = (map['extraRuns'] as num).toInt();

    final event = switch (outcome) {
      BallOutcome.dot => BallEvent.dot(),
      BallOutcome.runs => BallEvent.runs(runsOffBat),
      BallOutcome.wide => BallEvent.wide(),
      BallOutcome.noBall => BallEvent.noBall(),
      BallOutcome.bye => BallEvent.bye(extraRuns),
      BallOutcome.legBye => BallEvent.legBye(extraRuns),
      BallOutcome.wicket =>
        BallEvent.wicket(dismissal!, runsOffBat: runsOffBat),
    };

    return RecordedDelivery(
      overNumber: (map['overNumber'] as num).toInt(),
      ballInOverSeq: (map['ballInOverSeq'] as num).toInt(),
      rebowlSeq: (map['rebowlSeq'] as num).toInt(),
      displaySequence: (map['displaySequence'] as num).toInt(),
      strikerId: map['strikerId'] as String,
      nonStrikerId: map['nonStrikerId'] as String,
      bowlerId: map['bowlerId'] as String,
      event: event,
    );
  }
}
