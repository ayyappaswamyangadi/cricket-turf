import 'package:meta/meta.dart';

@immutable
class LeaderboardEntry {
  const LeaderboardEntry({required this.playerId, required this.value});

  final String playerId;
  final num value;

  static List<LeaderboardEntry> listFromMap(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .map(
          (e) => LeaderboardEntry(
            playerId: (e as Map)['playerId'] as String,
            value: (e['value'] as num?) ?? 0,
          ),
        )
        .toList();
  }
}
