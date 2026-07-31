import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:meta/meta.dart';

import 'bet_participant.dart';
import 'bet_settlement.dart';

/// Mirrors `bets/{betId}` — see shared/firestore-schema.md. `settlement`
/// is Cloud-Functions-only (computed by `completeMatch` or the
/// `settleBet` callable, see firebase/functions/src/lib/betSettlement.ts).
@immutable
class Bet {
  const Bet({
    required this.id,
    required this.matchId,
    required this.amountPerPlayer,
    required this.participants,
    required this.status,
    required this.createdBy,
    required this.createdAt,
    this.settlement,
  });

  final String id;
  final String matchId;
  final num amountPerPlayer;
  final List<BetParticipant> participants;
  final String status; // "open" | "settled"
  final String createdBy;
  final DateTime createdAt;
  final BetSettlement? settlement;

  bool get isSettled => status == 'settled';

  factory Bet.fromMap(String id, Map<String, dynamic> map) {
    return Bet(
      id: id,
      matchId: map['matchId'] as String? ?? '',
      amountPerPlayer: (map['amountPerPlayer'] as num?) ?? 0,
      participants: (map['participants'] as List? ?? const [])
          .map((e) => BetParticipant.fromMap(e as Map<String, dynamic>))
          .toList(),
      status: map['status'] as String? ?? 'open',
      createdBy: map['createdBy'] as String? ?? '',
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      settlement: BetSettlement.tryFromMap(map['settlement'] as Map<String, dynamic>?),
    );
  }
}
