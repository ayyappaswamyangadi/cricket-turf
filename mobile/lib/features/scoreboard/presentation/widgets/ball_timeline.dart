import 'package:flutter/material.dart';

import '../../../live_scoring/domain/scoring_engine/models/ball_outcome.dart';
import '../../../live_scoring/domain/scoring_engine/models/recorded_delivery.dart';

/// Ball-by-ball timeline grouped by over, e.g. "Over 1: 0.1 1 Run, 0.2
/// Dot, 0.3 Four, 0.4 Wide, 0.4 Six, 0.5 Wicket, 0.6 Two" — matching the
/// product spec's own example format.
class BallTimeline extends StatelessWidget {
  const BallTimeline({required this.deliveries, super.key});

  final List<RecordedDelivery> deliveries;

  String _describe(RecordedDelivery d) {
    final base = switch (d.outcome) {
      BallOutcome.dot => 'Dot',
      BallOutcome.runs => _runsLabel(d.event.runsOffBat),
      BallOutcome.wide => 'Wide',
      BallOutcome.noBall => 'No Ball',
      BallOutcome.bye => '${d.event.extraRuns} Bye',
      BallOutcome.legBye => '${d.event.extraRuns} Leg Bye',
      BallOutcome.wicket => 'Wicket',
    };
    return '${d.overBallLabel} $base';
  }

  String _runsLabel(int n) => switch (n) {
    1 => '1 Run',
    4 => 'Four',
    6 => 'Six',
    _ => '$n Runs',
  };

  @override
  Widget build(BuildContext context) {
    if (deliveries.isEmpty) {
      return const Text('No deliveries yet.');
    }
    final overs = <int, List<RecordedDelivery>>{};
    for (final d in deliveries) {
      overs.putIfAbsent(d.overNumber, () => []).add(d);
    }
    final overNumbers = overs.keys.toList()..sort();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: overNumbers.map((overNumber) {
        final ballsText = overs[overNumber]!.map(_describe).join(', ');
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: RichText(
            text: TextSpan(
              style: DefaultTextStyle.of(context).style,
              children: [
                TextSpan(
                  text: 'Over ${overNumber + 1}: ',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                TextSpan(text: ballsText),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
