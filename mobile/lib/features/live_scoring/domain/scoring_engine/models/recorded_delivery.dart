import 'package:meta/meta.dart';

import 'ball_event.dart';
import 'ball_outcome.dart';
import 'dismissal.dart';

/// A [BallEvent] plus the slot/sequence/participant bookkeeping needed to
/// persist it and to replay a full innings from scratch. Maps 1:1 to a
/// `balls/{ballId}` Firestore document — see shared/firestore-schema.md.
@immutable
class RecordedDelivery {
  const RecordedDelivery({
    required this.overNumber,
    required this.ballInOverSeq,
    required this.rebowlSeq,
    required this.displaySequence,
    required this.strikerId,
    required this.nonStrikerId,
    required this.bowlerId,
    required this.event,
  });

  final int overNumber;
  final int ballInOverSeq;
  final int rebowlSeq;
  final int displaySequence;
  final String strikerId;
  final String nonStrikerId;
  final String bowlerId;
  final BallEvent event;

  BallOutcome get outcome => event.outcome;
  int get totalRuns => event.totalRuns;
  bool get isLegalDelivery => event.isLegalDelivery;
  Dismissal? get dismissal => event.dismissal;

  /// Deterministic Firestore doc ID — see shared/firestore-schema.md's
  /// `balls` section for why this must be deterministic (idempotent
  /// offline-queued retries).
  String firestoreId(String inningsId) =>
      '${inningsId}_${overNumber}_${ballInOverSeq}_$rebowlSeq';

  /// Over-display label, e.g. "0.4" — same label repeats across a wide/
  /// no-ball and its rebowl, matching how umpires narrate an over aloud.
  String get overBallLabel => '$overNumber.$ballInOverSeq';
}
