import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:meta/meta.dart';

/// Mirrors `payments/{paymentId}` — created exclusively by the turf
/// cost-split Cloud Function on match close (see
/// firebase/functions/src/lib/turfSplit.ts). The client may only update
/// `status`/`paidAt`/`markedPaidBy` (admin mark-paid flow) — never
/// `amount`. See shared/firestore-schema.md.
@immutable
class Payment {
  const Payment({
    required this.id,
    required this.playerId,
    required this.matchId,
    required this.turfId,
    required this.amount,
    required this.status,
    required this.createdAt,
    this.paidAt,
    this.markedPaidBy,
  });

  final String id;
  final String playerId;
  final String matchId;
  final String turfId;
  final num amount;
  final String status; // "pending" | "paid"
  final DateTime createdAt;
  final DateTime? paidAt;
  final String? markedPaidBy;

  bool get isPaid => status == 'paid';

  factory Payment.fromMap(String id, Map<String, dynamic> map) {
    return Payment(
      id: id,
      playerId: map['playerId'] as String? ?? '',
      matchId: map['matchId'] as String? ?? '',
      turfId: map['turfId'] as String? ?? '',
      amount: (map['amount'] as num?) ?? 0,
      status: map['status'] as String? ?? 'pending',
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      paidAt: (map['paidAt'] as Timestamp?)?.toDate(),
      markedPaidBy: map['markedPaidBy'] as String?,
    );
  }
}
