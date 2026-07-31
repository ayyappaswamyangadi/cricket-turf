import 'package:meta/meta.dart';

/// Mirrors `teams/{teamId}` — a match-scoped roster (Team A / Team B for
/// one specific match), not a persistent club team. See
/// shared/firestore-schema.md.
@immutable
class Team {
  const Team({
    required this.id,
    required this.matchId,
    required this.name,
    required this.side,
    required this.playerIds,
    required this.captainId,
    required this.viceCaptainId,
    required this.wicketKeeperId,
  });

  final String id;
  final String matchId;
  final String name;
  final String side; // "A" | "B"
  final List<String> playerIds;
  final String captainId;
  final String viceCaptainId;
  final String wicketKeeperId;

  factory Team.fromMap(String id, Map<String, dynamic> map) {
    return Team(
      id: id,
      matchId: map['matchId'] as String? ?? '',
      name: map['name'] as String? ?? '',
      side: map['side'] as String? ?? 'A',
      playerIds: List<String>.from(map['playerIds'] as List? ?? const []),
      captainId: map['captainId'] as String? ?? '',
      viceCaptainId: map['viceCaptainId'] as String? ?? '',
      wicketKeeperId: map['wicketKeeperId'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'matchId': matchId,
      'name': name,
      'side': side,
      'playerIds': playerIds,
      'captainId': captainId,
      'viceCaptainId': viceCaptainId,
      'wicketKeeperId': wicketKeeperId,
    };
  }
}
