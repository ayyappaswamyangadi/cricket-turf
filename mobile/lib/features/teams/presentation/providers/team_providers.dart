import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/datasources/team_remote_datasource.dart';
import '../../data/repositories/team_repository_impl.dart';
import '../../domain/entities/team.dart';
import '../../domain/repositories/team_repository.dart';

final teamRepositoryProvider = Provider<TeamRepository>((ref) {
  return TeamRepositoryImpl(TeamRemoteDatasource(FirebaseFirestore.instance));
});

final teamProvider = StreamProvider.family<Team?, String>((ref, teamId) {
  if (!ref.watch(isSignedInProvider)) return Stream.value(null);
  return ref.watch(teamRepositoryProvider).watchTeam(teamId);
});
