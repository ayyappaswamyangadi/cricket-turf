import 'package:flutter/material.dart';

import '../../../players/domain/entities/player.dart';

/// Tap-only "player of the match" picker shown once, right before the
/// umpire finishes the match — see live_scoring_controller.dart's
/// `endInnings` doc for why this must happen before completion rather
/// than after (result.playerOfMatchId is Cloud-Functions-computed exactly
/// once, at that transition).
Future<Player?> showMvpDialog(BuildContext context, List<Player> matchPlayers) {
  return showDialog<Player>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Player of the match'),
      content: SizedBox(
        width: 320,
        height: 360,
        child: ListView(
          shrinkWrap: true,
          children: matchPlayers
              .map(
                (p) => ListTile(
                  title: Text(p.displayName),
                  onTap: () => Navigator.of(context).pop(p),
                ),
              )
              .toList(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Skip'),
        ),
      ],
    ),
  );
}
