import 'package:meta/meta.dart';

/// Mirrors the authoritative `innings/{inningsId}` doc — maintained by the
/// `onBallWrite` Cloud Function, not derived client-side, so every viewer
/// (not just the scoring umpire's device) sees the same numbers. See
/// shared/firestore-schema.md's `innings` section and
/// firebase/functions/src/triggers/onBallWrite.ts.
@immutable
class InningsSummary {
  const InningsSummary({
    required this.inningsNo,
    required this.battingTeamId,
    required this.bowlingTeamId,
    required this.runs,
    required this.wickets,
    required this.legalBallsBowled,
    required this.extrasTotal,
    required this.currentRunRate,
    required this.status,
    this.target,
    this.requiredRuns,
    this.requiredRunRate,
    this.ballsRemaining,
  });

  final int inningsNo;
  final String battingTeamId;
  final String bowlingTeamId;
  final int runs;
  final int wickets;
  final int legalBallsBowled;
  final int extrasTotal;
  final double currentRunRate;
  final String status;
  final int? target;
  final int? requiredRuns;
  final double? requiredRunRate;
  final int? ballsRemaining;

  int get overs => legalBallsBowled ~/ 6;
  int get ballsIntoOver => legalBallsBowled % 6;
  String get overDisplay => '$overs.$ballsIntoOver';

  factory InningsSummary.fromMap(Map<String, dynamic> map) {
    final extras = map['extras'] as Map<String, dynamic>? ?? const {};
    final extrasTotal = (extras['wides'] as num? ?? 0) +
        (extras['noBalls'] as num? ?? 0) +
        (extras['byes'] as num? ?? 0) +
        (extras['legByes'] as num? ?? 0);
    return InningsSummary(
      inningsNo: (map['inningsNo'] as num?)?.toInt() ?? 1,
      battingTeamId: map['battingTeamId'] as String? ?? '',
      bowlingTeamId: map['bowlingTeamId'] as String? ?? '',
      runs: (map['runs'] as num?)?.toInt() ?? 0,
      wickets: (map['wickets'] as num?)?.toInt() ?? 0,
      legalBallsBowled: (map['legalBallsBowled'] as num?)?.toInt() ?? 0,
      extrasTotal: extrasTotal.toInt(),
      currentRunRate: (map['currentRunRate'] as num?)?.toDouble() ?? 0,
      status: map['status'] as String? ?? 'in_progress',
      target: (map['target'] as num?)?.toInt(),
      requiredRuns: (map['requiredRuns'] as num?)?.toInt(),
      requiredRunRate: (map['requiredRunRate'] as num?)?.toDouble(),
      ballsRemaining: (map['ballsRemaining'] as num?)?.toInt(),
    );
  }
}
