import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/firestore_paths.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../matches/presentation/providers/match_providers.dart';
import '../../../teams/presentation/providers/team_providers.dart';
import '../../data/datasources/live_scoring_remote_datasource.dart';
import '../../domain/scoring_engine/models/ball_event.dart';
import '../../domain/scoring_engine/models/recorded_delivery.dart';
import '../../domain/scoring_engine/models/scoring_result.dart';
import '../../domain/scoring_engine/scoring_engine.dart';
import '../../domain/scoring_engine/scoring_rule_violation.dart';
import 'live_scoring_view_state.dart';

final liveScoringDatasourceProvider = Provider<LiveScoringRemoteDatasource>((ref) {
  return LiveScoringRemoteDatasource(FirebaseFirestore.instance);
});

/// Owns the single [ScoringEngine] instance for one live-scoring session.
///
/// Design: this controller's local engine is the sole write-authority for
/// the duration of the screen being open — only the assigned umpire's
/// device has Firestore write access to `balls`/`innings` for this match
/// (see firestore.rules), so there is no concurrent-writer scenario to
/// reconcile. On (re)build, the engine is reconstructed via
/// [ScoringEngine.replay] from whatever `balls` docs already exist, so
/// force-quitting and reopening the app loses at most a not-yet-bowled
/// "I just picked the next bowler" selection — never a scored delivery.
class LiveScoringController extends FamilyAsyncNotifier<LiveScoringViewState, String> {
  late ScoringEngine _engine;
  late String _inningsId;
  late String _recordedBy;

  @override
  Future<LiveScoringViewState> build(String matchId) async {
    final datasource = ref.read(liveScoringDatasourceProvider);
    final match = await ref.read(matchRepositoryProvider).watchMatch(matchId).first;
    if (match == null) {
      throw StateError('Match $matchId not found.');
    }
    final inningsNo = match.currentInningsNo ?? 1;
    final battingTeamId = inningsNo == 1
        ? match.battingFirstTeamId!
        : (match.battingFirstTeamId == match.teamAId ? match.teamBId : match.teamAId);
    final bowlingTeamId =
        battingTeamId == match.teamAId ? match.teamBId : match.teamAId;

    _inningsId = datasource.inningsId(matchId, inningsNo);
    _recordedBy = ref.read(authStateProvider).valueOrNull?.uid ?? '';

    // createInnings() for innings 2 happens explicitly in endInnings()
    // below, but nothing analogous ever ran for innings 1 — recordToss()
    // only flips the match doc to `live`. Without this doc existing
    // before the first ball, onBallWrite's existence-guard silently
    // no-ops for every ball of the whole innings, leaving
    // innings/{id}_1.runs undefined forever (and matchCompletion.ts's
    // result comparison reading undefined as neither greater nor lesser,
    // always falling through to "Match tied" regardless of the actual
    // scores). Create it here, once — guarded so re-entering this screen
    // mid-innings doesn't reset progress other viewers (scoreboard) are
    // already seeing.
    if (inningsNo == 1) {
      final inningsSnap = await FirebaseFirestore.instance
          .collection(FirestorePaths.innings)
          .doc(_inningsId)
          .get();
      if (!inningsSnap.exists) {
        await datasource.createInnings(
          matchId: matchId,
          inningsNo: 1,
          battingTeamId: battingTeamId,
          bowlingTeamId: bowlingTeamId,
        );
      }
    }

    // Read the target straight off this innings' own doc — createInnings()
    // already wrote it correctly (from the client's own just-computed
    // first-innings score) when innings 2 was created. Re-deriving it here
    // by reading innings 1's `runs` field instead used to race the
    // onBallWrite Cloud Function, which hasn't necessarily finished
    // aggregating the final ball yet — that raced value could come back
    // as 0/1, making the chase look instantly "complete".
    int? target;
    if (inningsNo == 2) {
      final inningsSnap = await FirebaseFirestore.instance
          .collection(FirestorePaths.innings)
          .doc(_inningsId)
          .get();
      target = (inningsSnap.data()?['target'] as num?)?.toInt();
    }

    final battingTeam = await ref.read(teamRepositoryProvider).watchTeam(battingTeamId).first;
    final bowlingTeam = await ref.read(teamRepositoryProvider).watchTeam(bowlingTeamId).first;

    // All out once wickets reach squad size - 1 (need at least one pair
    // to keep batting) — not a hardcoded 10, so turf sides with fewer
    // than 11 players still end their innings at the right wicket.
    final squadSize = battingTeam?.playerIds.length ?? 11;
    final maxWickets = squadSize > 1 ? squadSize - 1 : 1;

    final existingDeliveries = await datasource.watchDeliveries(_inningsId).first;
    _engine = ScoringEngine.replay(
      inningsNo: inningsNo,
      totalOvers: match.overs,
      deliveries: existingDeliveries,
      target: target,
      maxWickets: maxWickets,
    );

    return LiveScoringViewState(
      matchId: matchId,
      inningsId: _inningsId,
      inningsState: _engine.state,
      battingPlayerIds: battingTeam?.playerIds ?? const [],
      bowlingPlayerIds: bowlingTeam?.playerIds ?? const [],
    );
  }

  void setOpeners({required String strikerId, required String nonStrikerId}) {
    _engine.setOpeners(strikerId: strikerId, nonStrikerId: nonStrikerId);
    ref.read(liveScoringDatasourceProvider).updateLiveParticipants(
      inningsId: _inningsId,
      strikerId: strikerId,
      nonStrikerId: nonStrikerId,
    );
    _refreshState();
  }

  Future<void> setBowler(String bowlerId) async {
    _engine.setBowler(bowlerId);
    final datasource = ref.read(liveScoringDatasourceProvider);
    await datasource.updateLiveParticipants(
      inningsId: _inningsId,
      bowlerId: bowlerId,
    );
    // First bowler of a fresh second innings: this is the signal that
    // scoring is about to resume, so flip the match back to `live` (it
    // was set to `innings_break` by endInnings() below).
    final current = state.valueOrNull;
    if (current != null && current.inningsState.legalBallsBowled == 0) {
      await datasource.setMatchLive(current.matchId);
    }
    _refreshState();
  }

  /// Injury/emergency substitution: replaces one of the two batsmen
  /// currently at the crease without recording a delivery or a wicket.
  /// See [ScoringEngine.substituteBatsman] for why this only becomes
  /// durable once the next ball is recorded.
  void substituteBatsman({required String outgoingId, required String incomingId}) {
    _engine.substituteBatsman(outgoingId: outgoingId, incomingId: incomingId);
    ref.read(liveScoringDatasourceProvider).updateLiveParticipants(
      inningsId: _inningsId,
      strikerId: _engine.currentStrikerId,
      nonStrikerId: _engine.currentNonStrikerId,
    );
    _refreshState();
  }

  /// Commits one delivery and returns the [ScoringResult] so the calling
  /// screen can react synchronously (show the "end of over" banner, or
  /// prompt to end the innings) without that transient event being
  /// threaded through persisted state.
  Future<ScoringResult> recordOutcome(BallEvent event) async {
    final current = state.requireValue;
    final result = _engine.applyDelivery(event);
    await ref.read(liveScoringDatasourceProvider).writeDelivery(
      matchId: current.matchId,
      inningsId: _inningsId,
      delivery: result.delivery,
      recordedBy: _recordedBy,
    );
    _refreshState();
    return result;
  }

  /// Corrects a normal (non-extra, non-wicket) delivery's run count —
  /// see [ScoringEngine.replayWithCorrectedRuns] for exactly what this
  /// can/can't change. Callers are expected to only offer this for a
  /// ball in the innings' currently in-progress over (a live_scoring_
  /// screen restriction, not enforced here) — [isAdmin] instead gates
  /// the one thing that genuinely needs the extra privilege: if the
  /// correction means a later ball should never have been bowled (the
  /// chase was already won by then), deleting that stale doc requires
  /// admin per firestore.rules, so a non-admin hitting that case is
  /// told to ask an admin rather than left with a partial edit.
  Future<void> editDeliveryRuns({
    required int overNumber,
    required int ballInOverSeq,
    required int rebowlSeq,
    required int newRuns,
    required bool isAdmin,
  }) async {
    final before = _engine.state.deliveries;
    final editIndex = before.indexWhere(
      (d) =>
          d.overNumber == overNumber &&
          d.ballInOverSeq == ballInOverSeq &&
          d.rebowlSeq == rebowlSeq,
    );
    if (editIndex == -1) return;

    final corrected = _engine.replayWithCorrectedRuns(
      overNumber: overNumber,
      ballInOverSeq: ballInOverSeq,
      rebowlSeq: rebowlSeq,
      newRuns: newRuns,
    );
    final toDelete = before.sublist(corrected.length);
    if (toDelete.isNotEmpty && !isAdmin) {
      throw const ScoringRuleViolation(
        'That correction means a later ball should not have been bowled — '
        'ask an admin to make this specific edit.',
      );
    }

    final datasource = ref.read(liveScoringDatasourceProvider);
    final current = state.requireValue;
    for (final d in corrected.sublist(editIndex)) {
      await datasource.writeDelivery(
        matchId: current.matchId,
        inningsId: _inningsId,
        delivery: d,
        recordedBy: _recordedBy,
      );
    }
    for (final d in toDelete) {
      await datasource.deleteDelivery(inningsId: _inningsId, delivery: d);
    }

    _engine = ScoringEngine.replay(
      inningsNo: _engine.inningsNo,
      totalOvers: _engine.totalOvers,
      deliveries: corrected,
      target: _engine.target,
      maxWickets: _engine.maxWickets,
    );
    _refreshState();
  }

  /// Ends the current innings. For innings 1, sets up innings 2 (swapped
  /// batting/bowling teams, target = this innings' final runs + 1) and
  /// puts the match in `innings_break` until the umpire picks the new
  /// openers/bowler (see [setBowler]'s auto-resume-to-live). For innings
  /// 2, completes the match — triggering `onMatchWrite`'s `completeMatch`
  /// server-side (stats/turf/bets/notifications). [turfHoursPlayed] and
  /// [mvpPlayerId] are only used (and required by the UI) when this ends
  /// the whole match — see [LiveScoringRemoteDatasource.completeMatch]'s
  /// doc for why they must be set in this same call.
  Future<void> endInnings({num? turfHoursPlayed, String? mvpPlayerId}) async {
    final current = state.requireValue;
    final datasource = ref.read(liveScoringDatasourceProvider);
    await datasource.completeInnings(_inningsId);

    if (_engine.inningsNo == 1) {
      final match = await ref.read(matchRepositoryProvider).watchMatch(current.matchId).first;
      if (match == null) return;
      final firstInningsRuns = _engine.state.runs;
      final newBattingTeamId =
          match.battingFirstTeamId == match.teamAId ? match.teamBId : match.teamAId;
      final newBowlingTeamId = match.battingFirstTeamId!;
      await datasource.createInnings(
        matchId: current.matchId,
        inningsNo: 2,
        battingTeamId: newBattingTeamId,
        bowlingTeamId: newBowlingTeamId,
        target: firstInningsRuns + 1,
      );
      await FirebaseFirestore.instance
          .collection(FirestorePaths.matches)
          .doc(current.matchId)
          .update({'currentInningsNo': 2, 'status': 'innings_break'});
      // build() reads match/innings state with `ref.read`, not `ref.watch`
      // (deliberately, to avoid rebuilding mid-over on unrelated writes) —
      // so it won't notice the innings-2 transition on its own. Force a
      // rebuild now so the screen picks up the fresh (empty) innings 2
      // and re-enters the openers step.
      ref.invalidateSelf();
    } else {
      await datasource.completeMatch(
        current.matchId,
        turfHoursPlayed: turfHoursPlayed,
        mvpPlayerId: mvpPlayerId,
      );
    }
  }

  /// Explicit umpire "End match" action (abandonment or early stop) — sets
  /// the match to `completed` regardless of innings progress.
  Future<void> endMatch({num? turfHoursPlayed}) async {
    final current = state.requireValue;
    await ref
        .read(liveScoringDatasourceProvider)
        .completeMatch(current.matchId, turfHoursPlayed: turfHoursPlayed);
  }

  void _refreshState() {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(
      LiveScoringViewState(
        matchId: current.matchId,
        inningsId: current.inningsId,
        inningsState: _engine.state,
        battingPlayerIds: current.battingPlayerIds,
        bowlingPlayerIds: current.bowlingPlayerIds,
      ),
    );
  }
}

final liveScoringControllerProvider = AsyncNotifierProvider.family<
    LiveScoringController, LiveScoringViewState, String>(
  LiveScoringController.new,
);

/// Admin-only correction of a ball's runs from the scoreboard's ball-by-
/// ball view — unlike [LiveScoringController.editDeliveryRuns], this
/// works for ANY over (not just the innings' current one) and even
/// after the match has completed, since it has no dependency on a live
/// scoring session being open. Builds a scratch [ScoringEngine] from
/// whatever deliveries are already on hand, applies the same
/// [ScoringEngine.replayWithCorrectedRuns] correction, and writes back
/// only what changed.
///
/// Deliberately does NOT retroactively recompute anything derived from
/// the pre-correction numbers — player career stats, turf cost splits,
/// and bet settlements are all computed exactly once by
/// matchCompletion.ts when the match first completes. A correction made
/// after that point fixes the raw ball record and this innings'
/// summary, but those already-applied side effects are not reversed or
/// redone; treat this as a scorecard/audit correction, not a way to
/// retroactively change who won a bet.
Future<void> editHistoricalDeliveryRuns({
  required WidgetRef ref,
  required String matchId,
  required String inningsId,
  required int inningsNo,
  required int totalOvers,
  required int maxWickets,
  required int? target,
  required List<RecordedDelivery> deliveries,
  required int overNumber,
  required int ballInOverSeq,
  required int rebowlSeq,
  required int newRuns,
  required String recordedBy,
}) async {
  final editIndex = deliveries.indexWhere(
    (d) =>
        d.overNumber == overNumber &&
        d.ballInOverSeq == ballInOverSeq &&
        d.rebowlSeq == rebowlSeq,
  );
  if (editIndex == -1) return;

  final engine = ScoringEngine.replay(
    inningsNo: inningsNo,
    totalOvers: totalOvers,
    deliveries: deliveries,
    target: target,
    maxWickets: maxWickets,
  );
  final corrected = engine.replayWithCorrectedRuns(
    overNumber: overNumber,
    ballInOverSeq: ballInOverSeq,
    rebowlSeq: rebowlSeq,
    newRuns: newRuns,
  );

  final datasource = ref.read(liveScoringDatasourceProvider);
  for (final d in corrected.sublist(editIndex)) {
    await datasource.writeDelivery(
      matchId: matchId,
      inningsId: inningsId,
      delivery: d,
      recordedBy: recordedBy,
    );
  }
  for (final d in deliveries.sublist(corrected.length)) {
    await datasource.deleteDelivery(inningsId: inningsId, delivery: d);
  }
}
