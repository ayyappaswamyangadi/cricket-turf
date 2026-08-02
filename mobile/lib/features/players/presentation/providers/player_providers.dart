import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/datasources/player_remote_datasource.dart';
import '../../data/repositories/player_repository_impl.dart';
import '../../domain/entities/player.dart';
import '../../domain/repositories/player_repository.dart';

final playerRepositoryProvider = Provider<PlayerRepository>((ref) {
  return PlayerRepositoryImpl(
    PlayerRemoteDatasource(FirebaseFirestore.instance, FirebaseFunctions.instance),
  );
});

/// The signed-in user's own full profile doc (name/nickname/photo/stats/
/// turf) — `authStateProvider` only carries uid/email/role from the auth
/// token, so screens needing the rest (home dashboard, profile screen)
/// watch this instead.
final currentPlayerProvider = StreamProvider<Player?>((ref) {
  final authState = ref.watch(authStateProvider);
  final uid = authState.valueOrNull?.uid;
  if (uid == null) return Stream.value(null);
  return ref.watch(playerRepositoryProvider).watchPlayer(uid);
});

/// All active players — used by team selection, admin roster management,
/// and leaderboards. Gated on isSignedInProvider — see allMatchesProvider's
/// doc comment for why.
final activePlayersProvider = StreamProvider<List<Player>>((ref) {
  if (!ref.watch(isSignedInProvider)) return Stream.value(const []);
  return ref.watch(playerRepositoryProvider).watchActivePlayers();
});
