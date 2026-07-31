import 'package:flutter/material.dart';

import '../../../players/domain/entities/player.dart';
import '../../domain/entities/bowling_entry.dart';

class BowlingFiguresTable extends StatelessWidget {
  const BowlingFiguresTable({
    required this.entries,
    required this.playersById,
    super.key,
  });

  final List<BowlingEntry> entries;
  final Map<String, Player> playersById;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columns: const [
          DataColumn(label: Text('Bowler')),
          DataColumn(label: Text('O'), numeric: true),
          DataColumn(label: Text('R'), numeric: true),
          DataColumn(label: Text('W'), numeric: true),
          DataColumn(label: Text('Econ'), numeric: true),
        ],
        rows: entries
            .map(
              (e) => DataRow(
                cells: [
                  DataCell(Text(playersById[e.playerId]?.displayName ?? e.playerId)),
                  DataCell(Text(e.oversDisplay)),
                  DataCell(Text('${e.runsConceded}')),
                  DataCell(Text('${e.wickets}')),
                  DataCell(Text(e.economy.toStringAsFixed(2))),
                ],
              ),
            )
            .toList(),
      ),
    );
  }
}
