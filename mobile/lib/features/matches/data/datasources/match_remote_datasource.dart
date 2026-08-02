import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../../../../core/constants/firestore_paths.dart';
import '../../../../core/error/exceptions.dart';
import '../../domain/entities/match.dart';
import '../../domain/entities/new_match_input.dart';

class MatchRemoteDatasource {
  MatchRemoteDatasource(this._firestore, this._functions);

  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;

  CollectionReference<Map<String, dynamic>> get _matches =>
      _firestore.collection(FirestorePaths.matches);
  CollectionReference<Map<String, dynamic>> get _teams =>
      _firestore.collection(FirestorePaths.teams);

  Stream<List<Match>> watchAllMatches() {
    return _matches
        .orderBy('date', descending: true)
        .snapshots()
        .map(
          (snap) =>
              snap.docs.map((d) => Match.fromMap(d.id, d.data())).toList(),
        );
  }

  Stream<Match?> watchMatch(String matchId) {
    return _matches
        .doc(matchId)
        .snapshots()
        .map((snap) => snap.exists ? Match.fromMap(snap.id, snap.data()!) : null);
  }

  /// Pre-generates the match/teamA/teamB doc IDs client-side and writes all
  /// three in a single batch, so team docs always exist by the time the
  /// match doc referencing them is readable — no client ever observes a
  /// match with a dangling teamAId/teamBId.
  Future<String> createMatch(NewMatchInput input) async {
    try {
      final matchRef = _matches.doc();
      final teamARef = _teams.doc();
      final teamBRef = _teams.doc();

      final batch = _firestore.batch();
      batch.set(matchRef, {
        'name': input.name,
        'date': Timestamp.fromDate(input.date),
        'venue': input.venue,
        'turfId': input.turfId,
        'overs': input.overs,
        'teamAId': teamARef.id,
        'teamBId': teamBRef.id,
        'playerIds': input.allPlayerIds,
        'umpireId': input.umpireId,
        'status': 'scheduled',
        'toss': null,
        'battingFirstTeamId': null,
        'currentInningsNo': null,
        'result': null,
        'turfHoursPlayed': null,
        'turfCostTotal': null,
        'createdAt': FieldValue.serverTimestamp(),
        'createdBy': input.createdBy,
      });
      // Umpire is picked later at the openers step (see transferUmpire's
      // isInitial param), not at creation — so there's nothing to log
      // yet unless a caller happens to pass one in.
      if (input.umpireId != null) {
        batch.set(matchRef.collection(FirestorePaths.umpireLog).doc(), {
          'umpireId': input.umpireId,
          'assignedBy': input.createdBy,
          'action': 'initial',
          'assignedAt': FieldValue.serverTimestamp(),
        });
      }
      batch.set(teamARef, {
        'matchId': matchRef.id,
        'name': input.teamAName,
        'side': 'A',
        'playerIds': input.teamAPlayerIds,
        'captainId': input.teamACaptainId,
        'viceCaptainId': input.teamAViceCaptainId,
        'wicketKeeperId': input.teamAWicketKeeperId,
      });
      batch.set(teamBRef, {
        'matchId': matchRef.id,
        'name': input.teamBName,
        'side': 'B',
        'playerIds': input.teamBPlayerIds,
        'captainId': input.teamBCaptainId,
        'viceCaptainId': input.teamBViceCaptainId,
        'wicketKeeperId': input.teamBWicketKeeperId,
      });

      await batch.commit();
      return matchRef.id;
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Failed to create match.');
    }
  }

  /// Admin cleanup: removes the match doc plus everything scoped to it
  /// (both team docs, both innings docs, every recorded ball), and — if
  /// the match was completed — reverses every career-stat/leaderboard/
  /// turf-payment side effect matchCompletion.ts applied when it
  /// finished, so a deleted match doesn't linger in anyone's stats. This
  /// requires the Admin SDK (atomic multi-collection increments across
  /// other players' docs, which firestore.rules would never grant a
  /// client), so it's a Cloud Function rather than a client-side batch —
  /// see firebase/functions/src/callable/deleteMatch.ts for exactly what
  /// gets reversed (and the one thing that deliberately isn't: bet
  /// settlements, which never touch a player doc in the first place).
  Future<void> deleteMatch({required String matchId}) async {
    try {
      await _functions.httpsCallable('deleteMatch').call({'matchId': matchId});
    } on FirebaseFunctionsException catch (e) {
      throw ServerException(e.message ?? 'Failed to delete match.');
    }
  }

  /// Umpire handoff — every scoring permission moves to `newUmpireId`
  /// immediately, since matches.umpireId is the sole source of truth
  /// firestore.rules checks (see isUmpireForMatch), so updating it
  /// atomically revokes the outgoing umpire's access in the same write
  /// that grants the incoming one's. A subcollection (not an array field
  /// merged via arrayUnion) because arrayUnion can't embed a
  /// FieldValue.serverTimestamp() per entry, and the admin dashboard
  /// wants an accurately-timestamped history.
  ///
  /// [isInitial]: true for the very first assignment (picked at the
  /// openers step in live scoring, once the match doc's umpireId is
  /// still null — firestore.rules allows that write from any signed-in
  /// user, not just the current umpire/admin). false for a genuine
  /// mid-match handoff, which the current umpire/admin picks.
  Future<void> transferUmpire({
    required String matchId,
    required String newUmpireId,
    required String transferredBy,
    bool isInitial = false,
  }) async {
    try {
      final matchRef = _matches.doc(matchId);
      final batch = _firestore.batch();
      batch.update(matchRef, {'umpireId': newUmpireId});
      batch.set(matchRef.collection(FirestorePaths.umpireLog).doc(), {
        'umpireId': newUmpireId,
        'assignedBy': transferredBy,
        'action': isInitial ? 'initial' : 'transfer',
        'assignedAt': FieldValue.serverTimestamp(),
      });
      await batch.commit();
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Failed to transfer umpiring.');
    }
  }

  Future<void> recordToss({
    required String matchId,
    required String winnerTeamId,
    required String decision,
    required String battingFirstTeamId,
  }) async {
    try {
      await _matches.doc(matchId).update({
        'toss': {'winnerTeamId': winnerTeamId, 'decision': decision},
        'battingFirstTeamId': battingFirstTeamId,
        'currentInningsNo': 1,
        'status': 'live',
      });
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Failed to record toss.');
    }
  }
}
