import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/constants/firestore_paths.dart';
import '../../../../core/error/exceptions.dart';
import '../../domain/entities/payment.dart';
import '../../domain/entities/turf_venue.dart';

class TurfRemoteDatasource {
  TurfRemoteDatasource(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _turfs =>
      _firestore.collection(FirestorePaths.turf);
  CollectionReference<Map<String, dynamic>> get _payments =>
      _firestore.collection(FirestorePaths.payments);

  Stream<List<TurfVenue>> watchTurfs() {
    return _turfs
        .orderBy('name')
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => TurfVenue.fromMap(d.id, d.data()))
              .toList(),
        );
  }

  Future<String> createTurf(TurfVenue turf) async {
    try {
      final doc = await _turfs.add({
        ...turf.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      return doc.id;
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Failed to create turf.');
    }
  }

  Stream<List<Payment>> watchPaymentsForPlayer(String playerId) {
    return _payments
        .where('playerId', isEqualTo: playerId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs.map((d) => Payment.fromMap(d.id, d.data())).toList(),
        );
  }

  Stream<List<Payment>> watchAllPendingPayments() {
    return _payments
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .map(
          (snap) => snap.docs.map((d) => Payment.fromMap(d.id, d.data())).toList(),
        );
  }

  Future<void> markPaid(String paymentId, String markedPaidBy) async {
    try {
      await _payments.doc(paymentId).update({
        'status': 'paid',
        'paidAt': FieldValue.serverTimestamp(),
        'markedPaidBy': markedPaidBy,
      });
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Failed to mark payment paid.');
    }
  }

  Future<void> clearDuesForPlayer(String playerId, String markedPaidBy) async {
    try {
      final pending = await _payments
          .where('playerId', isEqualTo: playerId)
          .where('status', isEqualTo: 'pending')
          .get();
      if (pending.docs.isEmpty) return;
      final batch = _firestore.batch();
      for (final doc in pending.docs) {
        batch.update(doc.reference, {
          'status': 'paid',
          'paidAt': FieldValue.serverTimestamp(),
          'markedPaidBy': markedPaidBy,
        });
      }
      await batch.commit();
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Failed to clear dues.');
    }
  }
}
