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

  Future<String> createPlayer({
    required String name,
    required String nickname,
    required String mobileNumber,
  }) async {
    try {
      final doc = await _players.add({
        'name': name,
        'nickname': nickname,
        'mobileNumber': mobileNumber,
        'photoUrl': null,
        'role': 'player',
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(),
        'stats': const {
          'totalMatches': 0,
          'matchesWon': 0,
          'matchesLost': 0,
          'runs': 0,
          'ballsFaced': 0,
          'strikeRate': 0,
          'fours': 0,
          'sixes': 0,
          'ducks': 0,
          'timesOut': 0,
          'average': 0,
          'highestScore': 0,
          'wickets': 0,
          'ballsBowled': 0,
          'runsConceded': 0,
          'economy': 0,
          'catches': 0,
          'runOuts': 0,
          'playerOfMatchCount': 0,
        },
        'turf': const {'totalDue': 0, 'totalPaid': 0, 'pendingAmount': 0},
        'fcmTokens': const [],
        'isGuest': true,
      });
      return doc.id;
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Failed to add player.');
    }
  }

  Future<void> updateProfile(String playerId, Map<String, dynamic> fields) async {
    try {
      await _players.doc(playerId).update(fields);
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Failed to update profile.');
    }
  }

  /// Atomically reserves [usernameLower] (must already be normalized to
  /// lowercase by the caller) and sets it as this player's `nickname` in
  /// the same write — a transaction, not a separate exists-check-then-
  /// write, so two people racing for the same username can't both
  /// "win" it. `usernames/{usernameLower}`'s existence is the source of
  /// truth for uniqueness; firestore.rules makes both docs permanent
  /// once written (see that file's doc comments).
  Future<void> claimUsername({
    required String playerId,
    required String usernameLower,
    required Map<String, dynamic> otherProfileFields,
  }) async {
    final usernameRef = _firestore.collection('usernames').doc(usernameLower);
    final playerRef = _players.doc(playerId);
    try {
      await _firestore.runTransaction((txn) async {
        final existing = await txn.get(usernameRef);
        if (existing.exists) {
          throw UsernameTakenException(usernameLower);
        }
        txn.set(usernameRef, {
          'uid': playerId,
          'createdAt': FieldValue.serverTimestamp(),
        });
        txn.update(playerRef, {
          ...otherProfileFields,
          'nickname': usernameLower,
        });
      });
    } on UsernameTakenException {
      rethrow;
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Failed to claim username.');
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
