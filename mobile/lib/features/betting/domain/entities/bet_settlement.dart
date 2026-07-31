import 'package:meta/meta.dart';

@immutable
class BetPlayerStatus {
  const BetPlayerStatus({
    required this.playerId,
    required this.direction,
    required this.amount,
    required this.status,
  });

  final String playerId;

  /// "receive" | "pay"
  final String direction;
  final num amount;

  /// "pending" | "paid"
  final String status;

  factory BetPlayerStatus.fromMap(Map<String, dynamic> map) {
    return BetPlayerStatus(
      playerId: map['playerId'] as String,
      direction: map['direction'] as String,
      amount: (map['amount'] as num?) ?? 0,
      status: map['status'] as String? ?? 'pending',
    );
  }
}

@immutable
class BetSettlement {
  const BetSettlement({
    required this.winningTeamId,
    required this.winners,
    required this.losers,
    required this.payoutPerWinner,
    required this.payoutPerLoser,
    required this.perPlayerStatus,
  });

  final String winningTeamId;
  final List<String> winners;
  final List<String> losers;
  final num payoutPerWinner;
  final num payoutPerLoser;
  final List<BetPlayerStatus> perPlayerStatus;

  static BetSettlement? tryFromMap(Map<String, dynamic>? map) {
    if (map == null) return null;
    return BetSettlement(
      winningTeamId: map['winningTeamId'] as String? ?? '',
      winners: List<String>.from(map['winners'] as List? ?? const []),
      losers: List<String>.from(map['losers'] as List? ?? const []),
      payoutPerWinner: (map['payoutPerWinner'] as num?) ?? 0,
      payoutPerLoser: (map['payoutPerLoser'] as num?) ?? 0,
      perPlayerStatus: (map['perPlayerStatus'] as List? ?? const [])
          .map((e) => BetPlayerStatus.fromMap(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
