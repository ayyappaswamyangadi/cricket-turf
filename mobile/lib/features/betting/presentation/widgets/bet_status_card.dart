import 'package:flutter/material.dart';

import '../../../players/domain/entities/player.dart';
import '../../domain/entities/bet.dart';

/// Shown on the match detail screen once a bet exists — the stake, who
/// picked what, and (once settled) who owes/receives what.
class BetStatusCard extends StatelessWidget {
  const BetStatusCard({required this.bet, required this.playersById, super.key});

  final Bet bet;
  final Map<String, Player> playersById;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Bet: ₹${bet.amountPerPlayer} per player', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: bet.participants
                  .map(
                    (p) => Chip(
                      label: Text(
                        '${playersById[p.playerId]?.displayName ?? p.playerId} (${p.teamPicked})',
                      ),
                    ),
                  )
                  .toList(),
            ),
            if (bet.settlement != null) ...[
              const Divider(height: 24),
              Text('Settled — Team ${bet.settlement!.winningTeamId} won',
                  style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 8),
              ...bet.settlement!.perPlayerStatus.map((s) {
                final name = playersById[s.playerId]?.displayName ?? s.playerId;
                final verb = s.direction == 'receive' ? 'receives' : 'pays';
                return Text(
                  '$name $verb ₹${s.amount} — ${s.status}',
                  style: Theme.of(context).textTheme.bodySmall,
                );
              }),
            ] else
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Not settled yet — settles automatically when the match ends.'),
              ),
          ],
        ),
      ),
    );
  }
}
