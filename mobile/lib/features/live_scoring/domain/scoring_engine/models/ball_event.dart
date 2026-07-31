import 'package:meta/meta.dart';

import 'ball_outcome.dart';
import 'dismissal.dart';

/// What the umpire just tapped — the engine's sole input. Constructed via
/// the named factories below so call sites can't build an inconsistent
/// combination (e.g. a "wide" with `runsOffBat: 3`).
@immutable
class BallEvent {
  const BallEvent._({
    required this.outcome,
    required this.runsOffBat,
    required this.extraRuns,
    this.dismissal,
  });

  factory BallEvent.dot() =>
      const BallEvent._(outcome: BallOutcome.dot, runsOffBat: 0, extraRuns: 0);

  factory BallEvent.runs(int runs) {
    assert(runs >= 0 && runs <= 6, 'runs off the bat must be 0-6');
    return BallEvent._(
      outcome: BallOutcome.runs,
      runsOffBat: runs,
      extraRuns: 0,
    );
  }

  /// Custom rule: a wide always contributes exactly 1 extra run — the app
  /// does not model runs run on a wide. Does not advance the over slot.
  factory BallEvent.wide() => const BallEvent._(
    outcome: BallOutcome.wide,
    runsOffBat: 0,
    extraRuns: 1,
  );

  /// Custom rule (deliberate deviation from standard cricket, per product
  /// spec): a no-ball awards ZERO runs automatically. The ball must be
  /// re-bowled as a separate, normally-scored [BallEvent] — do not combine
  /// runs with this event.
  factory BallEvent.noBall() => const BallEvent._(
    outcome: BallOutcome.noBall,
    runsOffBat: 0,
    extraRuns: 0,
  );

  factory BallEvent.bye(int runs) {
    assert(runs >= 1 && runs <= 6, 'byes must be 1-6');
    return BallEvent._(outcome: BallOutcome.bye, runsOffBat: 0, extraRuns: runs);
  }

  factory BallEvent.legBye(int runs) {
    assert(runs >= 1 && runs <= 6, 'leg byes must be 1-6');
    return BallEvent._(
      outcome: BallOutcome.legBye,
      runsOffBat: 0,
      extraRuns: runs,
    );
  }

  /// [dismissal] must already have `newBatsmanId` resolved by the UI's
  /// wicket dialog (type → out player → new batsman) before this event is
  /// constructed — UNLESS this is the innings' 10th wicket, in which case
  /// there is no replacement and the caller passes `newBatsmanId: null`
  /// (the innings ends immediately regardless). Runs completed before the
  /// dismissal (e.g. a run out attempting a second run) are passed via
  /// [runsOffBat].
  factory BallEvent.wicket(Dismissal dismissal, {int runsOffBat = 0}) {
    return BallEvent._(
      outcome: BallOutcome.wicket,
      runsOffBat: runsOffBat,
      extraRuns: 0,
      dismissal: dismissal,
    );
  }

  final BallOutcome outcome;
  final int runsOffBat;
  final int extraRuns;
  final Dismissal? dismissal;

  /// Total runs added to the innings score for this delivery. Custom rule:
  /// a no-ball always contributes 0, never `runsOffBat + extraRuns`.
  int get totalRuns =>
      outcome == BallOutcome.noBall ? 0 : runsOffBat + extraRuns;

  bool get isLegalDelivery => outcome.isLegalDelivery;
}
