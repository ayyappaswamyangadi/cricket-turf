import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/constants/firestore_paths.dart';
import '../../../../core/error/exceptions.dart';
import '../../domain/scoring_engine/models/recorded_delivery.dart';
import '../mappers/ball_mapper.dart';

class LiveScoringRemoteDatasource {
  LiveScoringRemoteDatasource(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _innings =>
      _firestore.collection(FirestorePaths.innings);
  CollectionReference<Map<String, dynamic>> get _balls =>
      _firestore.collection(FirestorePaths.balls);
  CollectionReference<Map<String, dynamic>> get _matches =>
      _firestore.collection(FirestorePaths.matches);

  /// Doc ID convention `${matchId}_${inningsNo}` — see
  /// shared/firestore-schema.md.
  String inningsId(String matchId, int inningsNo) => '${matchId}_$inningsNo';

  Future<void> createInnings({
    required String matchId,
    required int inningsNo,
    required String battingTeamId,
    required String bowlingTeamId,
    int? target,
  }) async {
    try {
      await _innings.doc(inningsId(matchId, inningsNo)).set({
        'matchId': matchId,
        'inningsNo': inningsNo,
        'battingTeamId': battingTeamId,
        'bowlingTeamId': bowlingTeamId,
        'runs': 0,
        'wickets': 0,
        'legalBallsBowled': 0,
        'extras': {'wides': 0, 'noBalls': 0, 'byes': 0, 'legByes': 0},
        'currentRunRate': 0,
        'target': target,
        'requiredRuns': target,
        'requiredRunRate': null,
        'ballsRemaining': null,
        'currentBatsmen': {'strikerId': null, 'nonStrikerId': null},
        'currentBowlerId': null,
        'status': 'in_progress',
        'completedAt': null,
      });
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Failed to start innings.');
    }
  }

  Stream<List<RecordedDelivery>> watchDeliveries(String inningsId) {
    return _balls
        .where('inningsId', isEqualTo: inningsId)
        .orderBy('displaySequence')
        .snapshots()
        .map((snap) => snap.docs.map((d) => BallMapper.fromMap(d.data())).toList());
  }

  Future<void> writeDelivery({
    required String matchId,
    required String inningsId,
    required RecordedDelivery delivery,
    required String recordedBy,
  }) async {
    try {
      final id = delivery.firestoreId(inningsId);
      final map = BallMapper.toMap(
        delivery: delivery,
        matchId: matchId,
        inningsId: inningsId,
        recordedBy: recordedBy,
      );
      // Deterministic ID + set() (not add()) — idempotent under offline
      // retry, per shared/firestore-schema.md's `balls` section.
      await _balls.doc(id).set(map);
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Failed to record delivery.');
    }
  }

  /// Removes a delivery that a correction has made moot — e.g. a ball
  /// that, after fixing an earlier over-count, turns out to have been
  /// bowled after the innings had already ended. Admin-only per
  /// firestore.rules (balls' `allow delete`).
  Future<void> deleteDelivery({
    required String inningsId,
    required RecordedDelivery delivery,
  }) async {
    try {
      await _balls.doc(delivery.firestoreId(inningsId)).delete();
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Failed to delete delivery.');
    }
  }

  Future<void> updateLiveParticipants({
    required String inningsId,
    String? strikerId,
    String? nonStrikerId,
    String? bowlerId,
  }) async {
    try {
      await _innings.doc(inningsId).set({
        'currentBatsmen': {
          'strikerId': strikerId,
          'nonStrikerId': nonStrikerId,
        },
        'currentBowlerId': bowlerId,
      }, SetOptions(merge: true));
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Failed to update live state.');
    }
  }

  Future<void> completeInnings(String inningsId) async {
    try {
      await _innings.doc(inningsId).set({
        'status': 'completed',
        'completedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Failed to end innings.');
    }
  }

  Future<void> advanceMatchToNextInnings(String matchId) async {
    try {
      await _matches.doc(matchId).update({
        'currentInningsNo': 2,
        'status': 'innings_break',
      });
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Failed to advance innings.');
    }
  }

  Future<void> setMatchLive(String matchId) async {
    try {
      await _matches.doc(matchId).update({'status': 'live'});
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Failed to resume match.');
    }
  }

  /// Setting status to `completed` triggers `onMatchWrite` ->
  /// `completeMatch` server-side (stats/turf/bets/notifications). Turf
  /// cost and MVP player-of-match-count are only applied if
  /// [turfHoursPlayed]/[mvpPlayerId] are already present on the match doc
  /// AT THE MOMENT this transition fires — the server-side trigger reads
  /// the doc once, on this exact write, and never again — so both must be
  /// set in this same update, not afterwards. See
  /// firebase/functions/src/triggers/onMatchWrite.ts and
  /// src/lib/turfSplit.ts / matchCompletion.ts.
  Future<void> completeMatch(
    String matchId, {
    num? turfHoursPlayed,
    String? mvpPlayerId,
  }) async {
    try {
      await _matches.doc(matchId).update({
        'status': 'completed',
        'turfHoursPlayed': ?turfHoursPlayed,
        'pendingMvpPlayerId': ?mvpPlayerId,
      });
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Failed to end match.');
    }
  }
}
