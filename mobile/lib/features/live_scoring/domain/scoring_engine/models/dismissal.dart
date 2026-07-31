import 'package:meta/meta.dart';

import 'ball_outcome.dart';

@immutable
class Dismissal {
  const Dismissal({
    required this.type,
    required this.playerOutId,
    this.fielderId,
    this.newBatsmanId,
  });

  final DismissalType type;
  final String playerOutId;

  /// Catcher for [DismissalType.caught], thrower/fielder for
  /// [DismissalType.runOut]. Null for dismissal types with no fielder.
  final String? fielderId;

  /// The replacement batsman. Required before the engine will accept this
  /// dismissal (see [ScoringEngine.applyDelivery] doc) — the UI's wicket
  /// dialog must resolve this before the delivery is committed.
  final String? newBatsmanId;

  Dismissal copyWith({String? newBatsmanId}) {
    return Dismissal(
      type: type,
      playerOutId: playerOutId,
      fielderId: fielderId,
      newBatsmanId: newBatsmanId ?? this.newBatsmanId,
    );
  }
}
