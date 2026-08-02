import 'package:meta/meta.dart';

import 'extras_breakdown.dart';
import 'fall_of_wicket.dart';
import 'over_state.dart';
import 'recorded_delivery.dart';

enum InningsStatus { inProgress, completed }

/// Full derived state of one innings, recomputed from the ordered delivery
/// log every time (see [ScoringEngine] doc for why replay-from-log is the
/// design, not incremental mutation) — so this is always cheap to rebuild
/// after an app restart or a Firestore stream reconnect.
@immutable
class InningsState {
  const InningsState({
    required this.inningsNo,
    required this.totalOvers,
    required this.deliveries,
    required this.overs,
    required this.runs,
    required this.wickets,
    required this.legalBallsBowled,
    required this.extras,
    required this.fallOfWickets,
    required this.status,
    this.maxWickets = 10,
    this.target,
    this.strikerId,
    this.nonStrikerId,
    this.currentBowlerId,
  });

  final int inningsNo;
  final int totalOvers;
  final List<RecordedDelivery> deliveries;
  final List<OverState> overs;
  final int runs;
  final int wickets;
  final int legalBallsBowled;
  final ExtrasBreakdown extras;
  final List<FallOfWicket> fallOfWickets;
  final InningsStatus status;

  /// Batting squad size - 1, not always 10 — see ScoringEngine.maxWickets.
  final int maxWickets;

  /// Set only for the second innings: first innings runs + 1.
  final int? target;

  final String? strikerId;
  final String? nonStrikerId;
  final String? currentBowlerId;

  int get totalLegalBalls => totalOvers * 6;

  int get oversCompleted => legalBallsBowled ~/ 6;
  int get ballsIntoCurrentOver => legalBallsBowled % 6;

  /// e.g. "8.3" for 8 overs and 3 balls bowled.
  String get overDisplay => '$oversCompleted.$ballsIntoCurrentOver';

  double get currentRunRate =>
      legalBallsBowled == 0 ? 0 : runs / (legalBallsBowled / 6);

  int? get requiredRuns => target == null ? null : target! - runs;

  int? get ballsRemaining =>
      target == null ? null : (totalLegalBalls - legalBallsBowled).clamp(0, totalLegalBalls);

  double? get requiredRunRate {
    if (target == null) return null;
    // Chase already won (or beyond it) — nothing further is "required".
    if (requiredRuns! <= 0) return 0;
    final remaining = ballsRemaining!;
    if (remaining == 0) return 0;
    return requiredRuns! / (remaining / 6);
  }

  int get wicketsRemaining => (maxWickets - wickets).clamp(0, maxWickets);

  bool get isChaseComplete => target != null && runs >= target!;

  bool get isAllOut => wickets >= maxWickets;

  bool get areOversUp => legalBallsBowled >= totalLegalBalls;

  bool get isInningsComplete =>
      status == InningsStatus.completed ||
      isAllOut ||
      areOversUp ||
      isChaseComplete;

  /// Runs/balls of the current not-out partnership (since the last wicket
  /// fell, or from the innings start if none has fallen yet).
  (int runs, int balls) get currentPartnership {
    final lastFallBallIndex = fallOfWickets.isEmpty
        ? -1
        : deliveries.indexWhere(
            (d) =>
                d.dismissal != null &&
                d.overNumber == fallOfWickets.last.overNumber &&
                d.ballInOverSeq == fallOfWickets.last.ballInOverSeq,
          );
    final since = deliveries.sublist(lastFallBallIndex + 1);
    final partnershipRuns = since.fold(0, (sum, d) => sum + d.totalRuns);
    final partnershipBalls = since.where((d) => d.isLegalDelivery).length;
    return (partnershipRuns, partnershipBalls);
  }

  /// The most recent completed over's deliveries, for the "last over"
  /// scoreboard widget. Empty before the first over completes.
  List<RecordedDelivery> get lastOverDeliveries {
    final completedOvers = overs.where((o) => o.isComplete).toList();
    if (completedOvers.isEmpty) return const [];
    return completedOvers.last.deliveries;
  }
}
