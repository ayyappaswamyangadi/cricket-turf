import 'package:flutter/material.dart';

import '../../domain/scoring_engine/models/ball_outcome.dart';
import '../../domain/scoring_engine/models/recorded_delivery.dart';

/// Renders one over's deliveries (including rebowls) as a row of small
/// chips, e.g. "1 • 4 Wd 6 W 2" — the umpire's at-a-glance "this over so
/// far" view, matching the spec's ball-by-ball timeline example. Dot/runs
/// balls are tappable (to correct a mis-tapped value) when [onTapBall] is
/// given — wides/no-balls/byes/leg byes/wickets aren't editable this way,
/// see ScoringEngine.replayWithCorrectedRuns's doc for why.
class CurrentOverStrip extends StatelessWidget {
  const CurrentOverStrip({required this.deliveries, this.onTapBall, super.key});

  final List<RecordedDelivery> deliveries;
  final ValueChanged<RecordedDelivery>? onTapBall;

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
      return const Text('New over');
    }
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: deliveries.map((d) {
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
    );
  }
}
