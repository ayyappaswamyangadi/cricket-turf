import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/scoring_engine/models/ball_event.dart';

/// The umpire's entire input surface — tap only, per the product spec's
/// explicit "no typing required during scoring" requirement. Byes/leg-byes
/// open a small 1-6 run picker (itself tap-only) since they can be worth
/// more than one run; every other button commits immediately.
class OutcomeButtonGrid extends StatelessWidget {
  const OutcomeButtonGrid({
    required this.onOutcome,
    required this.onWicketTapped,
    super.key,
  });

  final void Function(BallEvent event) onOutcome;
  final VoidCallback onWicketTapped;

  Future<void> _pickExtraRuns(BuildContext context, String label) async {
    final runs = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text('$label — how many runs?'),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(6, (i) => i + 1)
                  .map(
                    (n) => ActionChip(
                      label: Text('$n'),
                      onPressed: () => Navigator.of(context).pop(n),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
    if (runs != null) {
      onOutcome(label == 'Bye' ? BallEvent.bye(runs) : BallEvent.legBye(runs));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.cricketColors;
    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 1.4,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        _OutcomeButton(label: '•', onTap: () => onOutcome(BallEvent.dot())),
        for (final n in [1, 2, 3, 5])
          _OutcomeButton(label: '$n', onTap: () => onOutcome(BallEvent.runs(n))),
        _OutcomeButton(
          label: '4',
          color: colors.boundary,
          onTap: () => onOutcome(BallEvent.runs(4)),
        ),
        _OutcomeButton(
          label: '6',
          color: colors.six,
          onTap: () => onOutcome(BallEvent.runs(6)),
        ),
        _OutcomeButton(
          label: 'Wide',
          color: colors.extra,
          onTap: () => onOutcome(BallEvent.wide()),
        ),
        _OutcomeButton(
          label: 'No Ball',
          color: colors.extra,
          onTap: () => onOutcome(BallEvent.noBall()),
        ),
        _OutcomeButton(
          label: 'Bye',
          color: colors.extra,
          onTap: () => _pickExtraRuns(context, 'Bye'),
        ),
        _OutcomeButton(
          label: 'Leg Bye',
          color: colors.extra,
          onTap: () => _pickExtraRuns(context, 'Leg Bye'),
        ),
        _OutcomeButton(
          label: 'WICKET',
          color: colors.wicket,
          onTap: onWicketTapped,
        ),
      ],
    );
  }
}

class _OutcomeButton extends StatelessWidget {
  const _OutcomeButton({required this.label, required this.onTap, this.color});

  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return FilledButton.tonal(
      style: color != null
          ? FilledButton.styleFrom(
              backgroundColor: color!.withValues(alpha: 0.18),
              foregroundColor: color,
            )
          : null,
      onPressed: onTap,
      child: Text(
        label,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
    );
  }
}
