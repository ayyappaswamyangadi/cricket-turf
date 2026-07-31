import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/constants/firestore_paths.dart';
import '../../../../core/error/exceptions.dart';
import '../../domain/entities/turf_venue.dart';

class TurfRemoteDatasource {
  TurfRemoteDatasource(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _turfs =>
      _firestore.collection(FirestorePaths.turf);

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
}
