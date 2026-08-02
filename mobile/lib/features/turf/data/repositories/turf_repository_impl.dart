import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/utils/result.dart';
import '../../domain/entities/payment.dart';
import '../../domain/entities/turf_venue.dart';
import '../../domain/repositories/turf_repository.dart';
import '../datasources/turf_remote_datasource.dart';

class TurfRepositoryImpl implements TurfRepository {
  TurfRepositoryImpl(this._datasource);

  final TurfRemoteDatasource _datasource;

  @override
  Stream<List<TurfVenue>> watchTurfs() => _datasource.watchTurfs();

  @override
  Future<Result<String>> createTurf({
    required String name,
    String? address,
    required num ratePerHour,
  }) async {
    try {
      final id = await _datasource.createTurf(
        TurfVenue(id: '', name: name, address: address, ratePerHour: ratePerHour),
      );
      return Result.ok(id);
    } on ServerException catch (e) {
      return Result.err(UnknownFailure(e.message));
    }
  }

  @override
  Stream<List<Payment>> watchPaymentsForPlayer(String playerId) =>
      _datasource.watchPaymentsForPlayer(playerId);

  @override
  Stream<List<Payment>> watchAllPendingPayments() =>
      _datasource.watchAllPendingPayments();

  @override
  Future<Result<void>> markPaid({
    required String paymentId,
    required String markedPaidBy,
  }) async {
    try {
      await _datasource.markPaid(paymentId, markedPaidBy);
      return const Result.ok(null);
    } on ServerException catch (e) {
      return Result.err(UnknownFailure(e.message));
    }
  }

  @override
  Future<Result<void>> clearDuesForPlayer({
    required String playerId,
    required String markedPaidBy,
  }) async {
    try {
      await _datasource.clearDuesForPlayer(playerId, markedPaidBy);
      return const Result.ok(null);
    } on ServerException catch (e) {
      return Result.err(UnknownFailure(e.message));
    }
  }
}
