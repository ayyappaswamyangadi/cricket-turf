import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/loading_overlay.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../providers/bet_providers.dart';

/// Player capability: "View betting history" — every bet the signed-in
/// player has taken part in, with settlement status once the match ends.
class BettingHistoryScreen extends ConsumerWidget {
  const BettingHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final betsAsync = ref.watch(myBetsProvider);
    final myUid = ref.watch(authStateProvider).valueOrNull?.uid;

    return Scaffold(
      appBar: AppBar(title: const Text('Betting history')),
      body: betsAsync.when(
        loading: () => const LoadingOverlay(),
        error: (e, _) => ErrorState(message: '$e'),
        data: (bets) {
          if (bets.isEmpty) {
            return const EmptyState(
              message: 'No bets yet.',
              icon: Icons.casino_outlined,
            );
          }
          return ListView.builder(
            itemCount: bets.length,
            itemBuilder: (context, index) {
              final bet = bets[index];
              final myPick = bet.participants
                  .firstWhere((p) => p.playerId == myUid, orElse: () => bet.participants.first)
                  .teamPicked;
              final myStatus = bet.settlement?.perPlayerStatus
                  .where((s) => s.playerId == myUid)
                  .firstOrNull;

              return ListTile(
                title: Text('₹${bet.amountPerPlayer} — picked Team $myPick'),
                subtitle: Text(DateFormat.yMMMd().format(bet.createdAt)),
                trailing: myStatus != null
                    ? Text(
                        '${myStatus.direction == 'receive' ? '+' : '-'}₹${myStatus.amount} '
                        '(${myStatus.status})',
                      )
                    : Text(bet.isSettled ? 'Settled' : 'Open'),
              );
            },
          );
        },
      ),
    );
  }
}
