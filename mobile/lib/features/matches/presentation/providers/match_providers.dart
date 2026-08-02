import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/datasources/match_remote_datasource.dart';
import '../../data/repositories/match_repository_impl.dart';
import '../../domain/entities/match.dart';
import '../../domain/repositories/match_repository.dart';

final matchRepositoryProvider = Provider<MatchRepository>((ref) {
  return MatchRepositoryImpl(
    MatchRemoteDatasource(FirebaseFirestore.instance, FirebaseFunctions.instance),
  );
});

// Gated on isSignedInProvider rather than listening unconditionally: a
// Firestore stream that gets a permission-denied (e.g. because it started
// listening a beat before the auth token was attached) never retries on
// its own, so starting it only once we know we're signed in avoids that
// race instead of requiring an app restart to recover from it.
final allMatchesProvider = StreamProvider<List<Match>>((ref) {
  if (!ref.watch(isSignedInProvider)) return Stream.value(const []);
  return ref.watch(matchRepositoryProvider).watchAllMatches();
});

final matchProvider = StreamProvider.family<Match?, String>((ref, matchId) {
  if (!ref.watch(isSignedInProvider)) return Stream.value(null);
  return ref.watch(matchRepositoryProvider).watchMatch(matchId);
});
