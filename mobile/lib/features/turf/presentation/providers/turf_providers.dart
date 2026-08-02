import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/firestore_paths.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/datasources/turf_remote_datasource.dart';
import '../../data/repositories/turf_repository_impl.dart';
import '../../domain/entities/payment.dart';
import '../../domain/entities/turf_venue.dart';
import '../../domain/repositories/turf_repository.dart';

final turfRepositoryProvider = Provider<TurfRepository>((ref) {
  return TurfRepositoryImpl(TurfRemoteDatasource(FirebaseFirestore.instance));
});

final turfsProvider = StreamProvider<List<TurfVenue>>((ref) {
  if (!ref.watch(isSignedInProvider)) return Stream.value(const []);
  return ref.watch(turfRepositoryProvider).watchTurfs();
});

/// The signed-in player's own turf payment history.
final myPaymentsProvider = StreamProvider<List<Payment>>((ref) {
  final uid = ref.watch(authStateProvider).valueOrNull?.uid;
  if (uid == null) return Stream.value(const []);
  return ref.watch(turfRepositoryProvider).watchPaymentsForPlayer(uid);
});

/// Admin-only: every payment still pending, across all players.
final allPendingPaymentsProvider = StreamProvider<List<Payment>>((ref) {
  if (!ref.watch(isSignedInProvider)) return Stream.value(const []);
  return ref.watch(turfRepositoryProvider).watchAllPendingPayments();
});

/// Overall turf paid/pending totals, precomputed by the same Cloud
/// Function that maintains statistics/overall (see
/// firebase/functions/src/lib/statistics.ts). The full statistics feature
/// (leaderboards etc.) lands in M10 — this is just the two turf fields.
final turfExpenseTotalsProvider = StreamProvider<(num paid, num pending)>((ref) {
  if (!ref.watch(isSignedInProvider)) return Stream.value((0, 0));
  return FirebaseFirestore.instance
      .collection(FirestorePaths.statistics)
      .doc('overall')
      .snapshots()
      .map((snap) {
        final data = snap.data();
        return (
          (data?['turfPaidTotal'] as num?) ?? 0,
          (data?['turfPendingTotal'] as num?) ?? 0,
        );
      });
});
