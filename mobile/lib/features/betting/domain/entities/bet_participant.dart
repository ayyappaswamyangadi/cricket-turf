import 'package:meta/meta.dart';

@immutable
class BetParticipant {
  const BetParticipant({required this.playerId, required this.teamPicked});

  final String playerId;

  /// "A" | "B"
  final String teamPicked;

  factory BetParticipant.fromMap(Map<String, dynamic> map) {
    return BetParticipant(
      playerId: map['playerId'] as String,
      teamPicked: map['teamPicked'] as String,
    );
  }

  Map<String, dynamic> toMap() => {'playerId': playerId, 'teamPicked': teamPicked};
}
