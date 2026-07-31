import 'package:meta/meta.dart';

@immutable
class TossResult {
  const TossResult({required this.winnerTeamId, required this.decision});

  final String winnerTeamId;

  /// "bat" | "bowl"
  final String decision;

  static TossResult? tryFromMap(Map<String, dynamic>? map) {
    if (map == null) return null;
    return TossResult(
      winnerTeamId: map['winnerTeamId'] as String? ?? '',
      decision: map['decision'] as String? ?? 'bat',
    );
  }

  Map<String, dynamic> toMap() => {
    'winnerTeamId': winnerTeamId,
    'decision': decision,
  };
}
