import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/snack_bar_extensions.dart';
import '../../../players/domain/entities/player.dart';
import '../../domain/entities/bet.dart';
import '../providers/bet_providers.dart';

/// Shown on the match detail screen once a bet exists — the stake, who
/// picked what, and (once settled) who owes/receives what. Admins can
/// mark each participant's settlement paid once they've squared up in
/// person (firestore.rules only lets an admin write to `bets`, so this
/// isn't a self-serve "I paid" button for the player themselves).
class BetStatusCard extends ConsumerWidget {
  const BetStatusCard({
    required this.bet,
    required this.playersById,
    required this.isAdmin,
    super.key,
  });

  final Bet bet;
  final Map<String, Player> playersById;
  final bool isAdmin;

  Future<void> _markPaid(BuildContext context, WidgetRef ref, String playerId) async {
    final result = await ref
        .read(betRepositoryProvider)
        .markSettlementPaid(betId: bet.id, playerId: playerId);
    if (!context.mounted) return;
    result.when(
      ok: (_) {},
      err: (failure) => context.showSnack(failure.message),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
                final isPending = s.status == 'pending';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '$name $verb ₹${s.amount} — ${s.status}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      if (isAdmin && isPending)
                        TextButton(
                          onPressed: () => _markPaid(context, ref, s.playerId),
                          child: const Text('Mark paid'),
                        ),
                    ],
                  ),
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
