import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/firestore_paths.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../live_scoring/domain/scoring_engine/models/recorded_delivery.dart';
import '../../../live_scoring/presentation/providers/live_scoring_controller.dart';
import '../../domain/entities/innings_summary.dart';

/// Authoritative live/final summary for one innings — reads the
/// Cloud-Functions-maintained `innings/{inningsId}` doc directly (not a
/// client-side replay), so every viewer sees the same numbers regardless
/// of whether they're the scoring umpire. Returns null if the innings
/// hasn't started yet.
final inningsSummaryProvider = StreamProvider.family<InningsSummary?, String>((
  ref,
  inningsId,
) {
  if (!ref.watch(isSignedInProvider)) return Stream.value(null);
  return FirebaseFirestore.instance
      .collection(FirestorePaths.innings)
      .doc(inningsId)
      .snapshots()
      .map((snap) => snap.exists ? InningsSummary.fromMap(snap.data()!) : null);
});

/// Full ball-by-ball log for one innings, ordered by `displaySequence` —
/// used to derive batting/bowling scorecards, fall of wickets, the
/// worm-graph series, and the ball-by-ball timeline. All signed-in users
/// can read `balls` per firestore.rules.
final inningsDeliveriesProvider =
    StreamProvider.family<List<RecordedDelivery>, String>((ref, inningsId) {
      if (!ref.watch(isSignedInProvider)) return Stream.value(const []);
      return ref
          .watch(liveScoringDatasourceProvider)
          .watchDeliveries(inningsId);
    });
