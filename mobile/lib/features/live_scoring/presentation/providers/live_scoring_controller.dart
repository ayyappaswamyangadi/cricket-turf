import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/firestore_paths.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../matches/presentation/providers/match_providers.dart';
import '../../../teams/presentation/providers/team_providers.dart';
import '../../data/datasources/live_scoring_remote_datasource.dart';
import '../../domain/scoring_engine/models/ball_event.dart';
import '../../domain/scoring_engine/models/scoring_result.dart';
import '../../domain/scoring_engine/scoring_engine.dart';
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

    int? target;
    if (inningsNo == 2) {
      final firstInningsSnap = await FirebaseFirestore.instance
          .collection(FirestorePaths.innings)
          .doc(datasource.inningsId(matchId, 1))
          .get();
      target = ((firstInningsSnap.data()?['runs'] as num?) ?? 0).toInt() + 1;
    }

    final existingDeliveries = await datasource.watchDeliveries(_inningsId).first;
    _engine = ScoringEngine.replay(
      inningsNo: inningsNo,
      totalOvers: match.overs,
      deliveries: existingDeliveries,
      target: target,
    );

    final battingTeam = await ref.read(teamRepositoryProvider).watchTeam(battingTeamId).first;
    final bowlingTeam = await ref.read(teamRepositoryProvider).watchTeam(bowlingTeamId).first;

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
