import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/constants/firestore_paths.dart';
import '../../../../core/error/exceptions.dart';
import '../../domain/entities/bet.dart';
import '../../domain/entities/bet_participant.dart';

class BetRemoteDatasource {
  BetRemoteDatasource(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _bets =>
      _firestore.collection(FirestorePaths.bets);

  Stream<Bet?> watchBetForMatch(String matchId) {
    return _bets
        .where('matchId', isEqualTo: matchId)
        .limit(1)
        .snapshots()
        .map((snap) => snap.docs.isEmpty ? null : Bet.fromMap(snap.docs.first.id, snap.docs.first.data()));
  }

  Stream<List<Bet>> watchMyBets(String playerId) {
    return _bets
        .where('participantIds', arrayContains: playerId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => Bet.fromMap(d.id, d.data())).toList());
  }

  Future<void> createBet({
    required String matchId,
    required num amountPerPlayer,
    required List<BetParticipant> participants,
    required String createdBy,
  }) async {
    try {
      await _bets.add({
        'matchId': matchId,
        'amountPerPlayer': amountPerPlayer,
        'participants': participants.map((p) => p.toMap()).toList(),
        'participantIds': participants.map((p) => p.playerId).toList(),
        'status': 'open',
        'settlement': null,
        'createdAt': FieldValue.serverTimestamp(),
        'createdBy': createdBy,
      });
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Failed to create bet.');
    }
  }

  Future<void> markSettlementPaid(String betId, String playerId) async {
    try {
      final snap = await _bets.doc(betId).get();
      final data = snap.data();
      if (data == null) return;
      final settlement = data['settlement'] as Map<String, dynamic>?;
      final rawList = settlement?['perPlayerStatus'] as List? ?? const [];
      final perPlayerStatus = List<Map<String, dynamic>>.from(
        rawList.map((e) => Map<String, dynamic>.from(e as Map)),
      );
      final updated = perPlayerStatus
          .map((e) => e['playerId'] == playerId ? {...e, 'status': 'paid'} : e)
          .toList();
      await _bets.doc(betId).update({'settlement.perPlayerStatus': updated});
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Failed to update settlement.');
    }
  }
}
