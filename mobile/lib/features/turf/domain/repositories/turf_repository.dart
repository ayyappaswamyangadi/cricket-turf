import '../../../../core/utils/result.dart';
import '../entities/payment.dart';
import '../entities/turf_venue.dart';

abstract class TurfRepository {
  Stream<List<TurfVenue>> watchTurfs();

  Future<Result<String>> createTurf({
    required String name,
    String? address,
    required num ratePerHour,
  });

  /// A player's own turf payment history (paid + pending), newest first.
  Stream<List<Payment>> watchPaymentsForPlayer(String playerId);

  /// Admin-only view: every payment still pending, across all players.
  Stream<List<Payment>> watchAllPendingPayments();

  /// Admin-only: marks one payment as paid. Only `status`/`paidAt`/
  /// `markedPaidBy` are writable per firestore.rules — `amount` can never
  /// be changed from the client.
  Future<Result<void>> markPaid({
    required String paymentId,
    required String markedPaidBy,
  });
}
