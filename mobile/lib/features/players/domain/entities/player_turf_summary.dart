import 'package:meta/meta.dart';

/// Also Cloud-Functions-maintained — see `turf.totalDue`/`totalPaid`/
/// `pendingAmount` in shared/firestore-schema.md.
@immutable
class PlayerTurfSummary {
  const PlayerTurfSummary({
    this.totalDue = 0,
    this.totalPaid = 0,
    this.pendingAmount = 0,
  });

  final num totalDue;
  final num totalPaid;
  final num pendingAmount;

  factory PlayerTurfSummary.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const PlayerTurfSummary();
    return PlayerTurfSummary(
      totalDue: (map['totalDue'] as num?) ?? 0,
      totalPaid: (map['totalPaid'] as num?) ?? 0,
      pendingAmount: (map['pendingAmount'] as num?) ?? 0,
    );
  }
}
