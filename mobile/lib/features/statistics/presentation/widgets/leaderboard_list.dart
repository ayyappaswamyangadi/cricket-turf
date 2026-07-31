import 'package:flutter/material.dart';

import '../../../players/domain/entities/player.dart';
import '../../domain/entities/leaderboard_entry.dart';

class LeaderboardList extends StatelessWidget {
  const LeaderboardList({
    required this.entries,
    required this.playersById,
    required this.valueLabel,
    this.formatValue,
    super.key,
  });

  final List<LeaderboardEntry> entries;
  final Map<String, Player> playersById;
  final String valueLabel;
  final String Function(num value)? formatValue;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: Text('No data for this period yet.')),
      );
    }
    return Column(
      children: entries.asMap().entries.map((indexed) {
        final rank = indexed.key + 1;
        final entry = indexed.value;
        final name = playersById[entry.playerId]?.displayName ?? entry.playerId;
        final value = formatValue != null
            ? formatValue!(entry.value)
            : entry.value.toString();
        return ListTile(
          leading: CircleAvatar(child: Text('$rank')),
          title: Text(name),
          trailing: Text('$value $valueLabel'),
        );
      }).toList(),
    );
  }
}
