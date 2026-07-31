import 'package:meta/meta.dart';

import '../../domain/scoring_engine/models/innings_state.dart';

/// What the live-scoring screen renders, plus the flags that decide which
/// modal step (openers, new bowler, innings-complete) to show over the
/// main scoring grid. Transient one-shot events (over just completed, a
/// delivery was just recorded) are surfaced via the `ScoringResult`
/// returned directly from `LiveScoringController.recordOutcome` instead of
/// being threaded through this persisted state — see that method's doc.
@immutable
class LiveScoringViewState {
  const LiveScoringViewState({
    required this.matchId,
    required this.inningsId,
    required this.inningsState,
    required this.battingPlayerIds,
    required this.bowlingPlayerIds,
  });

  final String matchId;
  final String inningsId;
  final InningsState inningsState;
  final List<String> battingPlayerIds;
  final List<String> bowlingPlayerIds;

  bool get needsOpeners =>
      inningsState.strikerId == null || inningsState.nonStrikerId == null;

  bool get needsNewBowler =>
      !needsOpeners && inningsState.currentBowlerId == null;

  bool get isInningsComplete => inningsState.isInningsComplete;

  bool get readyToScore => !needsOpeners && !needsNewBowler && !isInningsComplete;
}
