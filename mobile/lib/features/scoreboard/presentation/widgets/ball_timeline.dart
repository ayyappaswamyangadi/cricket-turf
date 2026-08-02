import 'package:flutter/material.dart';

import '../../../live_scoring/domain/scoring_engine/models/ball_outcome.dart';
import '../../../live_scoring/domain/scoring_engine/models/recorded_delivery.dart';
import '../../../players/domain/entities/player.dart';

/// Ball-by-ball timeline grouped by over — most recent over first, each
/// ball as a small colored badge with the over's total alongside it,
/// matching a Cricbuzz-style commentary feed rather than a single run-on
/// paragraph. Dot/runs balls are tappable (to correct a mis-recorded
/// value) when [onTapBall] is given — see CurrentOverStrip's doc for why
/// wides/no-balls/byes/leg byes/wickets aren't editable this way.
class BallTimeline extends StatelessWidget {
  const BallTimeline({
    required this.deliveries,
    required this.playersById,
    this.onTapBall,
    super.key,
  });

  final List<RecordedDelivery> deliveries;
  final Map<String, Player> playersById;
  final ValueChanged<RecordedDelivery>? onTapBall;

  /// Normally just one bowler — but "change bowler" (mid-over injury/
  /// correction) means an over's deliveries can carry more than one
  /// bowlerId, so this lists every distinct one in the order they
  /// actually bowled rather than assuming a single name for the over.
  String _bowlerNames(List<RecordedDelivery> balls) {
    final names = <String>[];
    for (final d in balls) {
      final name = playersById[d.bowlerId]?.displayName ?? d.bowlerId;
      if (names.isEmpty || names.last != name) names.add(name);
    }
    return names.toSet().join(', ');
  }

  bool _isEditable(RecordedDelivery d) =>
      d.outcome == BallOutcome.dot || d.outcome == BallOutcome.runs;

  String _labelFor(RecordedDelivery d) => switch (d.outcome) {
    BallOutcome.dot => '•',
    BallOutcome.runs => '${d.event.runsOffBat}',
    BallOutcome.wide => 'Wd',
    BallOutcome.noBall => 'Nb',
    BallOutcome.bye => 'B${d.event.extraRuns}',
    BallOutcome.legBye => 'Lb${d.event.extraRuns}',
    BallOutcome.wicket => 'W',
  };

  Color _colorFor(BuildContext context, RecordedDelivery d) {
    final scheme = Theme.of(context).colorScheme;
    if (d.dismissal != null) return scheme.error;
    if (d.event.runsOffBat == 4 || d.event.runsOffBat == 6) return scheme.primary;
    return scheme.onSurfaceVariant;
  }

  @override
  Widget build(BuildContext context) {
    if (deliveries.isEmpty) {
      return const Text('No deliveries yet.');
    }
    final overs = <int, List<RecordedDelivery>>{};
    for (final d in deliveries) {
      overs.putIfAbsent(d.overNumber, () => []).add(d);
    }
    // Most recent over first, like a live commentary feed.
    final overNumbers = overs.keys.toList()..sort((a, b) => b.compareTo(a));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: overNumbers.map((overNumber) {
        final balls = overs[overNumber]!;
        final overRuns = balls.fold<int>(0, (sum, d) => sum + d.totalRuns);
        final overWickets = balls.where((d) => d.dismissal != null).length;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Over ${overNumber + 1} • ${_bowlerNames(balls)}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Text(
                    '$overRuns run${overRuns == 1 ? '' : 's'}'
                    '${overWickets > 0 ? ', $overWickets wkt${overWickets == 1 ? '' : 's'}' : ''}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: balls.map((d) {
                  final chip = CircleAvatar(
                    radius: 16,
                    backgroundColor: _colorFor(context, d).withValues(alpha: 0.15),
                    child: Text(
                      _labelFor(d),
                      style: TextStyle(
                        color: _colorFor(context, d),
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  );
                  if (onTapBall == null || !_isEditable(d)) return chip;
                  return InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => onTapBall!(d),
                    child: chip,
                  );
                }).toList(),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
