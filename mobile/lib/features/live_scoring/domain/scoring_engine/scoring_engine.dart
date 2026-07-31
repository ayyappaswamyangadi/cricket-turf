import 'models/ball_event.dart';
import 'models/ball_outcome.dart';
import 'models/extras_breakdown.dart';
import 'models/fall_of_wicket.dart';
import 'models/innings_state.dart';
import 'models/over_state.dart';
import 'models/recorded_delivery.dart';
import 'models/scoring_result.dart';
import 'scoring_rule_violation.dart';

/// Pure-Dart state machine for one innings of ball-by-ball scoring.
///
/// Zero imports of `flutter`/`firebase_*` anywhere in this file or its
/// `models/` — this is deliberate so the highest-risk logic in the whole
/// app (see shared/firestore-schema.md's `balls` section for the custom
/// wide/no-ball rules this encodes) is testable with plain `dart test`,
/// no emulator, mock, device, or simulator required.
///
/// Design: state is always derived by replaying the ordered delivery log
/// ([_deliveries]), never mutated incrementally — so [state] is cheap to
/// recompute after an app restart or a Firestore stream reconnect (just
/// feed the same ordered `balls` docs back in via [ScoringEngine.replay]).
/// This also means a Cloud Function can independently re-verify a client's
/// arithmetic by running the equivalent replay in TypeScript (see
/// firebase/functions/src/lib/scoringMath.ts) against the same fixtures.
class ScoringEngine {
  ScoringEngine({
    required this.inningsNo,
    required this.totalOvers,
    this.target,
  });

  /// Rebuilds an engine from an already-recorded delivery log — e.g. after
  /// an app restart, or when a different device (or the umpire's own app
  /// reopening) needs to resume live scoring mid-innings. [deliveries] must
  /// already be ordered by `displaySequence` (the same order they were
  /// originally recorded in).
  factory ScoringEngine.replay({
    required int inningsNo,
    required int totalOvers,
    required List<RecordedDelivery> deliveries,
    int? target,
  }) {
    final engine = ScoringEngine(
      inningsNo: inningsNo,
      totalOvers: totalOvers,
      target: target,
    );
    for (final delivery in deliveries) {
      engine._deliveries.add(delivery);
      engine._strikerId = delivery.strikerId;
      engine._nonStrikerId = delivery.nonStrikerId;
      engine._currentBowlerId = delivery.bowlerId;
      engine._applyRotation(delivery);
    }
    // Mirror applyDelivery's own behavior: if the log ends exactly on a
    // completed over, force the caller to setBowler() again before the
    // next delivery — otherwise resuming after an app restart mid-over-
    // break would silently let the same bowler continue past the point
    // the umpire would normally be prompted to pick the next one.
    if (deliveries.isNotEmpty && !engine.state.isInningsComplete) {
      final last = deliveries.last;
      if (last.isLegalDelivery && last.ballInOverSeq == 6) {
        engine._currentBowlerId = null;
      }
    }
    return engine;
  }

  final int inningsNo;
  final int totalOvers;
  final int? target;

  final List<RecordedDelivery> _deliveries = [];
  String? _strikerId;
  String? _nonStrikerId;
  String? _currentBowlerId;

  /// Must be called once before the first [applyDelivery] of the innings.
  void setOpeners({required String strikerId, required String nonStrikerId}) {
    _strikerId = strikerId;
    _nonStrikerId = nonStrikerId;
  }

  /// Must be called before the first ball of every over (including the
  /// first over of the innings).
  void setBowler(String bowlerId) {
    _currentBowlerId = bowlerId;
  }

  String? get currentStrikerId => _strikerId;
  String? get currentNonStrikerId => _nonStrikerId;
  String? get currentBowlerId => _currentBowlerId;

  /// Commits one delivery. Throws [ScoringRuleViolation] if the innings has
  /// already ended, or if openers/bowler haven't been set yet.
  ScoringResult applyDelivery(BallEvent event) {
    if (state.isInningsComplete) {
      throw const ScoringRuleViolation(
        'Cannot record a delivery — this innings has already ended.',
      );
    }
    if (_strikerId == null || _nonStrikerId == null) {
      throw const ScoringRuleViolation(
        'Openers must be set via setOpeners() before scoring begins.',
      );
    }
    if (_currentBowlerId == null) {
      throw const ScoringRuleViolation(
        'A bowler must be set via setBowler() before this over can start.',
      );
    }

    final slot = _nextSlot();
    final delivery = RecordedDelivery(
      overNumber: slot.overNumber,
      ballInOverSeq: slot.ballInOverSeq,
      rebowlSeq: slot.rebowlSeq,
      displaySequence: _deliveries.length,
      strikerId: _strikerId!,
      nonStrikerId: _nonStrikerId!,
      bowlerId: _currentBowlerId!,
      event: event,
    );
    _deliveries.add(delivery);
    _applyRotation(delivery);

    final justCompletedOver =
        delivery.isLegalDelivery && delivery.ballInOverSeq == 6;
    OverSummary? overSummary;
    if (justCompletedOver) {
      final over = state.overs.firstWhere((o) => o.overNumber == slot.overNumber);
      overSummary = OverSummary(
        overNumber: over.overNumber,
        runs: over.runsThisOver,
        wickets: over.wicketsThisOver,
        bowlerId: over.bowlerId!,
      );
      // Bowler must be re-selected by the caller (setBowler) before the
      // next applyDelivery — the engine deliberately does not guess who
      // bowls the next over.
      _currentBowlerId = null;
    }

    return ScoringResult(
      delivery: delivery,
      overCompleted: overSummary,
      inningsCompleted: state.isInningsComplete,
    );
  }

  ({int overNumber, int ballInOverSeq, int rebowlSeq}) _nextSlot() {
    if (_deliveries.isEmpty) {
      return (overNumber: 0, ballInOverSeq: 1, rebowlSeq: 0);
    }
    final last = _deliveries.last;
    if (!last.isLegalDelivery) {
      // Wide or no-ball: same slot re-bowled.
      return (
        overNumber: last.overNumber,
        ballInOverSeq: last.ballInOverSeq,
        rebowlSeq: last.rebowlSeq + 1,
      );
    }
    if (last.ballInOverSeq >= 6) {
      return (overNumber: last.overNumber + 1, ballInOverSeq: 1, rebowlSeq: 0);
    }
    return (
      overNumber: last.overNumber,
      ballInOverSeq: last.ballInOverSeq + 1,
      rebowlSeq: 0,
    );
  }

  /// Applies strike rotation, wicket batsman replacement, and end-of-over
  /// rotation, in that order — mirrors how a real over actually unfolds
  /// (runs are completed, then a dismissal is resolved at whichever end,
  /// then ends swap regardless of the last ball's runs).
  void _applyRotation(RecordedDelivery delivery) {
    final event = delivery.event;

    final rotatingRuns = switch (event.outcome) {
      BallOutcome.dot || BallOutcome.runs || BallOutcome.wicket =>
        event.runsOffBat,
      BallOutcome.bye || BallOutcome.legBye => event.extraRuns,
      BallOutcome.wide || BallOutcome.noBall => 0,
    };
    if (rotatingRuns.isOdd) _swapStrike();

    final dismissal = event.dismissal;
    if (dismissal != null) {
      if (dismissal.playerOutId == _strikerId) {
        _strikerId = dismissal.newBatsmanId;
      } else if (dismissal.playerOutId == _nonStrikerId) {
        _nonStrikerId = dismissal.newBatsmanId;
      }
    }

    if (delivery.isLegalDelivery && delivery.ballInOverSeq == 6) {
      _swapStrike();
    }
  }

  void _swapStrike() {
    final tmp = _strikerId;
    _strikerId = _nonStrikerId;
    _nonStrikerId = tmp;
  }

  /// Full derived state, recomputed from [_deliveries] on every access.
  /// Cheap enough for this app's scale (a few hundred deliveries per
  /// innings) to not need memoization/invalidation bookkeeping.
  InningsState get state {
    var runs = 0;
    var wickets = 0;
    var legalBallsBowled = 0;
    var wides = 0, noBalls = 0, byes = 0, legByes = 0;
    final fallOfWickets = <FallOfWicket>[];
    final oversByNumber = <int, List<RecordedDelivery>>{};

    for (final d in _deliveries) {
      runs += d.totalRuns;
      if (d.isLegalDelivery) legalBallsBowled += 1;
      oversByNumber.putIfAbsent(d.overNumber, () => []).add(d);

      switch (d.outcome) {
        case BallOutcome.wide:
          wides += d.event.extraRuns;
        case BallOutcome.noBall:
          noBalls += 0; // custom rule: no automatic run to tally as an extra
        case BallOutcome.bye:
          byes += d.event.extraRuns;
        case BallOutcome.legBye:
          legByes += d.event.extraRuns;
        case BallOutcome.dot:
        case BallOutcome.runs:
        case BallOutcome.wicket:
          break;
      }

      if (d.dismissal != null) {
        wickets += 1;
        fallOfWickets.add(
          FallOfWicket(
            wicketNumber: wickets,
            teamRunsAtFall: runs,
            playerOutId: d.dismissal!.playerOutId,
            overNumber: d.overNumber,
            ballInOverSeq: d.ballInOverSeq,
          ),
        );
      }
    }

    final overs = oversByNumber.entries
        .map((e) => OverState(overNumber: e.key, deliveries: e.value))
        .toList()
      ..sort((a, b) => a.overNumber.compareTo(b.overNumber));

    final status = (wickets >= 10 || legalBallsBowled >= totalOvers * 6)
        ? InningsStatus.completed
        : InningsStatus.inProgress;

    return InningsState(
      inningsNo: inningsNo,
      totalOvers: totalOvers,
      deliveries: List.unmodifiable(_deliveries),
      overs: overs,
      runs: runs,
      wickets: wickets,
      legalBallsBowled: legalBallsBowled,
      extras: ExtrasBreakdown(
        wides: wides,
        noBalls: noBalls,
        byes: byes,
        legByes: legByes,
      ),
      fallOfWickets: fallOfWickets,
      status: status,
      target: target,
      strikerId: _strikerId,
      nonStrikerId: _nonStrikerId,
      currentBowlerId: _currentBowlerId,
    );
  }
}
