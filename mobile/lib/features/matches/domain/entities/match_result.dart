import 'package:meta/meta.dart';

@immutable
class MatchResult {
  const MatchResult({
    required this.winnerTeamId,
    required this.margin,
    required this.playerOfMatchId,
  });

  final String? winnerTeamId; // null on a tie
  final String margin;
  final String? playerOfMatchId;

  static MatchResult? tryFromMap(Map<String, dynamic>? map) {
    if (map == null) return null;
    return MatchResult(
      winnerTeamId: map['winnerTeamId'] as String?,
      margin: map['margin'] as String? ?? '',
      playerOfMatchId: map['playerOfMatchId'] as String?,
    );
  }
}
