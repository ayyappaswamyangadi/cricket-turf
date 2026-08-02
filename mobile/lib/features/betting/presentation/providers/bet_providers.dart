import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/datasources/bet_remote_datasource.dart';
import '../../data/repositories/bet_repository_impl.dart';
import '../../domain/entities/bet.dart';
import '../../domain/repositories/bet_repository.dart';

final betRepositoryProvider = Provider<BetRepository>((ref) {
  return BetRepositoryImpl(BetRemoteDatasource(FirebaseFirestore.instance));
});

final betForMatchProvider = StreamProvider.family<Bet?, String>((ref, matchId) {
  if (!ref.watch(isSignedInProvider)) return Stream.value(null);
  return ref.watch(betRepositoryProvider).watchBetForMatch(matchId);
});

final myBetsProvider = StreamProvider<List<Bet>>((ref) {
  final uid = ref.watch(authStateProvider).valueOrNull?.uid;
  if (uid == null) return Stream.value(const []);
  return ref.watch(betRepositoryProvider).watchMyBets(uid);
});
