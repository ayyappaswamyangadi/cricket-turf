import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/result.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/loading_overlay.dart';
import '../../../../core/widgets/snack_bar_extensions.dart';
import '../../../auth/domain/entities/app_role.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../turf/presentation/providers/turf_providers.dart';
import '../../domain/entities/player.dart';
import '../providers/player_providers.dart';
import '../widgets/add_player_dialog.dart';

/// Admin roster management: promote/demote roles (umpire/admin/player) and
/// deactivate players. Players can either sign up themselves (the
/// `onUserCreate` Cloud Function provisions their `players/{uid}` doc
/// automatically with role `player`) or be added here directly by an admin
/// for people who just show up to play and don't need app login — this
/// screen is also where an admin then grants elevated roles.
class AdminPlayersScreen extends ConsumerWidget {
  const AdminPlayersScreen({super.key});

  Future<void> _changeRole(
    BuildContext context,
    WidgetRef ref,
    Player player,
    AppRole role,
  ) async {
    final result = await ref
        .read(playerRepositoryProvider)
        .setRole(playerId: player.id, role: role);
    if (!context.mounted) return;
    result.when(
      ok: (_) => context.showSnack('${player.displayName} is now ${role.name}'),
      err: (failure) => context.showSnack(failure.message),
    );
  }

  Future<void> _toggleActive(BuildContext context, WidgetRef ref, Player player) async {
    final result = await ref
        .read(playerRepositoryProvider)
        .setActive(playerId: player.id, isActive: !player.isActive);
    if (!context.mounted) return;
    if (result case Err(:final failure)) {
      context.showSnack(failure.message);
    }
  }

  Future<void> _clearDues(BuildContext context, WidgetRef ref, Player player) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear dues?'),
        content: Text(
          'Marks all of ${player.displayName}\'s pending turf payments '
          '(₹${player.turf.pendingAmount} total) as paid.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (!context.mounted) return;

    final adminUid = ref.read(authStateProvider).valueOrNull?.uid;
    if (adminUid == null) return;
    final result = await ref
        .read(turfRepositoryProvider)
        .clearDuesForPlayer(playerId: player.id, markedPaidBy: adminUid);
    if (!context.mounted) return;
    result.when(
      ok: (_) => context.showSnack("${player.displayName}'s dues cleared."),
      err: (failure) => context.showSnack(failure.message),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playersAsync = ref.watch(activePlayersProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Manage players')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showAddPlayerDialog(context, ref),
        icon: const Icon(Icons.person_add_outlined),
        label: const Text('Add player'),
      ),
      body: playersAsync.when(
        loading: () => const LoadingOverlay(),
        error: (e, _) => ErrorState(message: '$e'),
        data: (players) {
          if (players.isEmpty) {
            return const EmptyState(
              message: 'No players yet — add one, or ask them to sign up.',
              icon: Icons.people_outline,
            );
          }
          return ListView.builder(
            itemCount: players.length,
            itemBuilder: (context, index) {
              final player = players[index];
              final hasDues = player.turf.pendingAmount > 0;
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ListTile(
                        leading: CircleAvatar(
                          child: Text(
                            player.displayName.isNotEmpty
                                ? player.displayName[0].toUpperCase()
                                : '?',
                          ),
                        ),
                        title: Text(player.displayName),
                        subtitle: Text(
                          player.mobileNumber.isEmpty ? '—' : player.mobileNumber,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            DropdownButton<AppRole>(
                              value: player.role,
                              items: AppRole.values
                                  .map(
                                    (r) =>
                                        DropdownMenuItem(value: r, child: Text(r.name)),
                                  )
                                  .toList(),
                              onChanged: (role) {
                                if (role != null) _changeRole(context, ref, player, role);
                              },
                            ),
                            IconButton(
                              icon: Icon(
                                player.isActive
                                    ? Icons.toggle_on
                                    : Icons.toggle_off_outlined,
                              ),
                              tooltip: player.isActive ? 'Deactivate' : 'Activate',
                              onPressed: () => _toggleActive(context, ref, player),
                            ),
                          ],
                        ),
                      ),
                      if (hasDues)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 12, 8),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Turf due: ₹${player.turf.pendingAmount}',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              TextButton(
                                onPressed: () => _clearDues(context, ref, player),
                                child: const Text('Clear dues'),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
