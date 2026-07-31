import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/constants/firestore_paths.dart';
import '../../domain/entities/team.dart';

class TeamRemoteDatasource {
  TeamRemoteDatasource(this._firestore);

  final FirebaseFirestore _firestore;

  Stream<Team?> watchTeam(String teamId) {
    return _firestore
        .collection(FirestorePaths.teams)
        .doc(teamId)
        .snapshots()
        .map((snap) => snap.exists ? Team.fromMap(snap.id, snap.data()!) : null);
  }
}
