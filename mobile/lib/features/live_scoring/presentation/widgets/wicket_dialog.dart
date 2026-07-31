import 'package:flutter/material.dart';

import '../../../players/domain/entities/player.dart';
import '../../domain/scoring_engine/models/ball_outcome.dart';
import '../../domain/scoring_engine/models/dismissal.dart';

class WicketDialogResult {
  const WicketDialogResult({required this.dismissal, required this.runsOffBat});

  final Dismissal dismissal;
  final int runsOffBat;
}

const _dismissalLabels = {
  DismissalType.bowled: 'Bowled',
  DismissalType.caught: 'Caught',
  DismissalType.lbw: 'LBW',
  DismissalType.runOut: 'Run Out',
  DismissalType.stumped: 'Stumped',
  DismissalType.hitWicket: 'Hit Wicket',
  DismissalType.retiredHurt: 'Retired Hurt',
};

/// Sequential tap-only flow: dismissal type -> out player -> (fielder, if
/// caught/run-out) -> new batsman (if any remain) -> (runs completed, if
/// a run out) -> done. Returns null if the umpire backs out at any step.
/// Matches the product spec's "Ask Type -> Select Out Player -> Select
/// New Batsman" wicket flow. Each step has its own explicit handler
/// (rather than a single generic "next step" table) so the terminal
/// condition per dismissal type is unambiguous.
Future<WicketDialogResult?> showWicketDialog(
  BuildContext context, {
  required Player striker,
  required Player nonStriker,
  required List<Player> bowlingTeamPlayers,
  required List<Player> availableNewBatsmen,
}) {
  return showDialog<WicketDialogResult>(
    context: context,
    barrierDismissible: false,
    builder: (context) => _WicketDialog(
      striker: striker,
      nonStriker: nonStriker,
      bowlingTeamPlayers: bowlingTeamPlayers,
      availableNewBatsmen: availableNewBatsmen,
    ),
  );
}

enum _Step { type, outPlayer, fielder, newBatsman, runOutRuns }

class _WicketDialog extends StatefulWidget {
  const _WicketDialog({
    required this.striker,
    required this.nonStriker,
    required this.bowlingTeamPlayers,
    required this.availableNewBatsmen,
  });

  final Player striker;
  final Player nonStriker;
  final List<Player> bowlingTeamPlayers;
  final List<Player> availableNewBatsmen;

  @override
  State<_WicketDialog> createState() => _WicketDialogState();
}

class _WicketDialogState extends State<_WicketDialog> {
  _Step _step = _Step.type;
  DismissalType? _type;
  Player? _outPlayer;
  Player? _fielder;
  Player? _newBatsman;

  bool get _needsFielder =>
      _type == DismissalType.caught || _type == DismissalType.runOut;

  void _onTypeSelected(DismissalType type) {
    setState(() {
      _type = type;
      _step = _Step.outPlayer;
    });
  }

  void _onOutPlayerSelected(Player player) {
    _outPlayer = player;
    if (_needsFielder) {
      setState(() => _step = _Step.fielder);
    } else {
      _goToNewBatsmanOrBeyond();
    }
  }

  void _onFielderSelected(Player player) {
    _fielder = player;
    _goToNewBatsmanOrBeyond();
  }

  void _goToNewBatsmanOrBeyond() {
    if (widget.availableNewBatsmen.isNotEmpty) {
      setState(() => _step = _Step.newBatsman);
    } else {
      _afterNewBatsmanStep();
    }
  }

  void _onNewBatsmanSelected(Player player) {
    _newBatsman = player;
    _afterNewBatsmanStep();
  }

  void _afterNewBatsmanStep() {
    if (_type == DismissalType.runOut) {
      setState(() => _step = _Step.runOutRuns);
    } else {
      _finish(runsOffBat: 0);
    }
  }

  void _onRunOutRunsSelected(int runs) => _finish(runsOffBat: runs);

  void _finish({required int runsOffBat}) {
    Navigator.of(context).pop(
      WicketDialogResult(
        dismissal: Dismissal(
          type: _type!,
          playerOutId: _outPlayer!.id,
          fielderId: _fielder?.id,
          newBatsmanId: _newBatsman?.id,
        ),
        runsOffBat: runsOffBat,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_titleFor(_step)),
      content: SizedBox(width: 320, child: _bodyFor(_step)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ],
    );
  }

  String _titleFor(_Step step) => switch (step) {
    _Step.type => 'How was the batter out?',
    _Step.outPlayer => 'Who is out?',
    _Step.fielder => 'Fielder?',
    _Step.newBatsman => 'New batsman',
    _Step.runOutRuns => 'Runs completed before the run out?',
  };

  Widget _bodyFor(_Step step) {
    switch (step) {
      case _Step.type:
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _dismissalLabels.entries
              .map(
                (e) => ActionChip(
                  label: Text(e.value),
                  onPressed: () => _onTypeSelected(e.key),
                ),
              )
              .toList(),
        );
      case _Step.outPlayer:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [widget.striker, widget.nonStriker]
              .map(
                (p) => ListTile(
                  title: Text(p.displayName),
                  onTap: () => _onOutPlayerSelected(p),
                ),
              )
              .toList(),
        );
      case _Step.fielder:
        return SizedBox(
          height: 300,
          child: ListView(
            shrinkWrap: true,
            children: widget.bowlingTeamPlayers
                .map(
                  (p) => ListTile(
                    title: Text(p.displayName),
                    onTap: () => _onFielderSelected(p),
                  ),
                )
                .toList(),
          ),
        );
      case _Step.newBatsman:
        return SizedBox(
          height: 300,
          child: ListView(
            shrinkWrap: true,
            children: widget.availableNewBatsmen
                .map(
                  (p) => ListTile(
                    title: Text(p.displayName),
                    onTap: () => _onNewBatsmanSelected(p),
                  ),
                )
                .toList(),
          ),
        );
      case _Step.runOutRuns:
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: List.generate(7, (i) => i)
              .map(
                (n) => ActionChip(
                  label: Text('$n'),
                  onPressed: () => _onRunOutRunsSelected(n),
                ),
              )
              .toList(),
        );
    }
  }
}
