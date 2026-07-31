import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/constants/firestore_paths.dart';
import '../../../../core/error/exceptions.dart';
import '../../domain/entities/match.dart';
import '../../domain/entities/new_match_input.dart';

class MatchRemoteDatasource {
  MatchRemoteDatasource(this._firestore);

  final FirebaseFirestore _firestore;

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
