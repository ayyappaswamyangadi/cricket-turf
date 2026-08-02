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

  /// Admin-only: marks every one of [playerId]'s currently-pending
  /// payments as paid in one action, instead of one match/payment at a
  /// time — e.g. when they've settled up in cash for everything they owe
  /// at once. Goes through the same per-payment `markPaid` write (and so
  /// the same `onPaymentWrite` trigger keeping `players/{id}.turf` in
  /// sync) for each one, just batched.
  Future<Result<void>> clearDuesForPlayer({
    required String playerId,
    required String markedPaidBy,
  });
}
