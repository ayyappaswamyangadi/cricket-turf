import 'package:flutter/material.dart';

import '../../../live_scoring/domain/scoring_engine/models/ball_outcome.dart';
import '../../../players/domain/entities/player.dart';
import '../../domain/entities/batting_entry.dart';

const _dismissalLabels = {
  DismissalType.bowled: 'b',
  DismissalType.caught: 'c',
  DismissalType.lbw: 'lbw',
  DismissalType.runOut: 'run out',
  DismissalType.stumped: 'st',
  DismissalType.hitWicket: 'hit wicket',
  DismissalType.retiredHurt: 'retired hurt',
};

class BattingScorecardTable extends StatelessWidget {
  const BattingScorecardTable({
    required this.entries,
    required this.playersById,
    super.key,
  });

  final List<BattingEntry> entries;
  final Map<String, Player> playersById;

  String _dismissalText(BattingEntry e) {
    if (!e.isOut) return 'not out';
    final type = e.dismissalType;
    if (type == null) return 'out';
    if (type == DismissalType.caught) {
      final fielder = playersById[e.dismissalFielderId]?.displayName ?? '?';
      final bowler = playersById[e.dismissalBowlerId]?.displayName ?? '?';
      return 'c. $fielder b. $bowler';
    }
    if (type == DismissalType.runOut) {
      final fielder = playersById[e.dismissalFielderId]?.displayName;
      return fielder != null ? 'run out ($fielder)' : 'run out';
    }
    if (type == DismissalType.stumped) {
      final fielder = playersById[e.dismissalFielderId]?.displayName ?? '?';
      final bowler = playersById[e.dismissalBowlerId]?.displayName ?? '?';
      return 'st. $fielder b. $bowler';
    }
    final bowler = playersById[e.dismissalBowlerId]?.displayName;
    final label = _dismissalLabels[type] ?? 'out';
    return bowler != null ? '$label. $bowler' : label;
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columns: const [
          DataColumn(label: Text('Batter')),
          DataColumn(label: Text('')),
          DataColumn(label: Text('R'), numeric: true),
          DataColumn(label: Text('B'), numeric: true),
          DataColumn(label: Text('4s'), numeric: true),
          DataColumn(label: Text('6s'), numeric: true),
          DataColumn(label: Text('SR'), numeric: true),
        ],
        rows: entries
            .map(
              (e) => DataRow(
                cells: [
                  DataCell(Text(playersById[e.playerId]?.displayName ?? e.playerId)),
                  DataCell(Text(_dismissalText(e), style: Theme.of(context).textTheme.bodySmall)),
                  DataCell(Text('${e.runs}')),
                  DataCell(Text('${e.ballsFaced}')),
                  DataCell(Text('${e.fours}')),
                  DataCell(Text('${e.sixes}')),
                  DataCell(Text(e.strikeRate.toStringAsFixed(1))),
                ],
              ),
            )
            .toList(),
      ),
    );
  }
}
