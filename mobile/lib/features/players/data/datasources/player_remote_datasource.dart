import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../../../../core/constants/firestore_paths.dart';
import '../../../../core/error/exceptions.dart';
import '../../../auth/domain/entities/app_role.dart';
import '../../domain/entities/player.dart';

class PlayerRemoteDatasource {
  PlayerRemoteDatasource(this._firestore, this._functions);

  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;

  CollectionReference<Map<String, dynamic>> get _players =>
      _firestore.collection(FirestorePaths.players);

  Stream<Player?> watchPlayer(String playerId) {
    return _players.doc(playerId).snapshots().map((snap) {
      if (!snap.exists) return null;
      return Player.fromMap(snap.id, snap.data()!);
    });
  }

  Stream<List<Player>> watchActivePlayers() {
    return _players
        .where('isActive', isEqualTo: true)
        .orderBy('name')
        .snapshots()
        .map(
          (snap) =>
              snap.docs.map((d) => Player.fromMap(d.id, d.data())).toList(),
        );
  }

  Future<void> updateProfile(String playerId, Map<String, dynamic> fields) async {
    try {
      await _players.doc(playerId).update(fields);
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Failed to update profile.');
    }
  }

  Future<void> setActive(String playerId, bool isActive) async {
    try {
      await _players.doc(playerId).update({'isActive': isActive});
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Failed to update player status.');
    }
  }

  Future<void> setRole(String playerId, AppRole role) async {
    try {
      await _functions.httpsCallable('setUserRole').call({
        'targetUid': playerId,
        'role': role.name,
      });
    } on FirebaseFunctionsException catch (e) {
      throw ServerException(e.message ?? 'Failed to update role.');
    }
  }
}
