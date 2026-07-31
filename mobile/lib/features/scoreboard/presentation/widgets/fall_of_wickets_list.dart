import 'package:flutter/material.dart';

import '../../../live_scoring/domain/scoring_engine/models/fall_of_wicket.dart';
import '../../../players/domain/entities/player.dart';

class FallOfWicketsList extends StatelessWidget {
  const FallOfWicketsList({
    required this.fallOfWickets,
    required this.playersById,
    super.key,
  });

  final List<FallOfWicket> fallOfWickets;
  final Map<String, Player> playersById;

  @override
  Widget build(BuildContext context) {
    if (fallOfWickets.isEmpty) {
      return const Text('No wickets yet.');
    }
    return Wrap(
      spacing: 12,
      runSpacing: 4,
      children: fallOfWickets.map((f) {
        final name = playersById[f.playerOutId]?.displayName ?? f.playerOutId;
        return Text(
          '${f.wicketNumber}-${f.teamRunsAtFall} ($name, ${f.overLabel} ov)',
          style: Theme.of(context).textTheme.bodySmall,
        );
      }).toList(),
    );
  }
}
