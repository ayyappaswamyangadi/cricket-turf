import 'package:flutter/material.dart';

import '../../../players/domain/entities/player.dart';

class RetireBatsmanDialogResult {
  const RetireBatsmanDialogResult({
    required this.outgoingId,
    required this.incomingId,
  });

  final String outgoingId;
  final String incomingId;
}

enum _Step { outgoing, incoming }

/// Two-step tap-only flow: which batsman is leaving -> who replaces them.
/// Returns null if the umpire backs out. See
/// [ScoringEngine.substituteBatsman]'s doc for why this doesn't touch the
/// ball log.
Future<RetireBatsmanDialogResult?> showRetireBatsmanDialog(
  BuildContext context, {
  required Player striker,
  required Player nonStriker,
  required List<Player> availableReplacements,
}) {
  return showDialog<RetireBatsmanDialogResult>(
    context: context,
    barrierDismissible: false,
    builder: (context) => _RetireBatsmanDialog(
      striker: striker,
      nonStriker: nonStriker,
      availableReplacements: availableReplacements,
    ),
  );
}

class _RetireBatsmanDialog extends StatefulWidget {
  const _RetireBatsmanDialog({
    required this.striker,
    required this.nonStriker,
    required this.availableReplacements,
  });

  final Player striker;
  final Player nonStriker;
  final List<Player> availableReplacements;

  @override
  State<_RetireBatsmanDialog> createState() => _RetireBatsmanDialogState();
}

class _RetireBatsmanDialogState extends State<_RetireBatsmanDialog> {
  _Step _step = _Step.outgoing;
  Player? _outgoing;

  void _onOutgoingSelected(Player player) {
    setState(() {
      _outgoing = player;
      _step = _Step.incoming;
    });
  }

  void _onIncomingSelected(Player player) {
    Navigator.of(context).pop(
      RetireBatsmanDialogResult(outgoingId: _outgoing!.id, incomingId: player.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        _step == _Step.outgoing ? 'Who is leaving the crease?' : 'Who is replacing them?',
      ),
      content: SizedBox(
        width: 320,
        height: 300,
        child: ListView(
          shrinkWrap: true,
          children: (_step == _Step.outgoing
                  ? [widget.striker, widget.nonStriker]
                  : widget.availableReplacements)
              .map(
                (p) => ListTile(
                  title: Text(p.displayName),
                  onTap: () => _step == _Step.outgoing
                      ? _onOutgoingSelected(p)
                      : _onIncomingSelected(p),
                ),
              )
              .toList(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
