import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/datasources/turf_remote_datasource.dart';
import '../../data/repositories/turf_repository_impl.dart';
import '../../domain/entities/turf_venue.dart';
import '../../domain/repositories/turf_repository.dart';

final turfRepositoryProvider = Provider<TurfRepository>((ref) {
  return TurfRepositoryImpl(TurfRemoteDatasource(FirebaseFirestore.instance));
});

final turfsProvider = StreamProvider<List<TurfVenue>>((ref) {
  return ref.watch(turfRepositoryProvider).watchTurfs();
});
