import '../../../../core/utils/result.dart';
import '../entities/turf_venue.dart';

abstract class TurfRepository {
  Stream<List<TurfVenue>> watchTurfs();

  /// Admin-only. Full rate-editing/multi-turf management UI lands in M7 —
  /// this exists now so match creation (M4) isn't blocked on an empty
  /// turf list for a brand-new group.
  Future<Result<String>> createTurf({
    required String name,
    String? address,
    required num ratePerHour,
  });
}
