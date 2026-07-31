import 'package:meta/meta.dart';

import '../../../live_scoring/domain/scoring_engine/models/ball_outcome.dart';

@immutable
class BattingEntry {
  const BattingEntry({
    required this.playerId,
    required this.runs,
    required this.ballsFaced,
    required this.fours,
    required this.sixes,
    required this.isOut,
    this.dismissalType,
    this.dismissalBowlerId,
    this.dismissalFielderId,
  });

  final String playerId;
  final int runs;
  final int ballsFaced;
  final int fours;
  final int sixes;
  final bool isOut;

  /// Raw dismissal data — kept unformatted here since rendering "c.
  /// Sharma b. Patel" requires resolving player names, which is a
  /// presentation-layer concern (needs the players lookup map).
  final DismissalType? dismissalType;
  final String? dismissalBowlerId;
  final String? dismissalFielderId;

  double get strikeRate => ballsFaced == 0 ? 0 : (runs * 100) / ballsFaced;
}
