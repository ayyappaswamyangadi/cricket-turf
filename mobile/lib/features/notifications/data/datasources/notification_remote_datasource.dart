import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/constants/firestore_paths.dart';
import '../../domain/entities/app_notification.dart';

class NotificationRemoteDatasource {
  NotificationRemoteDatasource(this._firestore);

  final FirebaseFirestore _firestore;

  Stream<List<AppNotification>> watchMyNotifications(String playerId) {
    return _firestore
        .collection(FirestorePaths.notifications)
        .where(
          Filter.or(
            Filter('targetPlayerIds', arrayContains: playerId),
            Filter('targetPlayerIds', isNull: true),
          ),
        )
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map(
          (snap) =>
              snap.docs.map((d) => AppNotification.fromMap(d.id, d.data())).toList(),
        );
  }

  Future<void> registerFcmToken(String playerId, String token) async {
    await _firestore.collection(FirestorePaths.players).doc(playerId).update({
      'fcmTokens': FieldValue.arrayUnion([token]),
    });
  }

  Future<void> removeFcmToken(String playerId, String token) async {
    await _firestore.collection(FirestorePaths.players).doc(playerId).update({
      'fcmTokens': FieldValue.arrayRemove([token]),
    });
  }
}
