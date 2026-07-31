import 'package:meta/meta.dart';

/// One entry in the "fall of wickets" list shown on the scorecard, e.g.
/// "2/45 (Sharma, 6.2 ov)".
@immutable
class FallOfWicket {
  const FallOfWicket({
    required this.wicketNumber,
    required this.teamRunsAtFall,
    required this.playerOutId,
    required this.overNumber,
    required this.ballInOverSeq,
  });

  final int wicketNumber;
  final int teamRunsAtFall;
  final String playerOutId;
  final int overNumber;
  final int ballInOverSeq;

  String get overLabel => '$overNumber.$ballInOverSeq';
}
