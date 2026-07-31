import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/result.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/loading_overlay.dart';
import '../../../auth/domain/entities/app_role.dart';
import '../../domain/entities/player.dart';
import '../providers/player_providers.dart';

/// Admin roster management: promote/demote roles (umpire/admin/player) and
/// deactivate players. Adding brand-new players happens by them signing up
/// themselves (see signup_screen.dart) — the `onUserCreate` Cloud Function
/// provisions their `players/{uid}` doc automatically with role `player`;
/// this screen is where an admin then grants elevated roles.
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
      ok: (_) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${player.displayName} is now ${role.name}')),
      ),
      err: (failure) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(failure.message))),
    );
  }

  Future<void> _toggleActive(BuildContext context, WidgetRef ref, Player player) async {
    final result = await ref
        .read(playerRepositoryProvider)
        .setActive(playerId: player.id, isActive: !player.isActive);
    if (!context.mounted) return;
    if (result case Err(:final failure)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playersAsync = ref.watch(activePlayersProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Manage players')),
      body: playersAsync.when(
        loading: () => const LoadingOverlay(),
        error: (e, _) => ErrorState(message: '$e'),
        data: (players) {
          if (players.isEmpty) {
            return const EmptyState(
              message: 'No players yet — ask them to sign up.',
              icon: Icons.people_outline,
            );
          }
          return ListView.builder(
            itemCount: players.length,
            itemBuilder: (context, index) {
              final player = players[index];
              return ListTile(
                leading: CircleAvatar(
                  child: Text(
                    player.displayName.isNotEmpty
                        ? player.displayName[0].toUpperCase()
                        : '?',
                  ),
                ),
                title: Text(player.displayName),
                subtitle: Text(player.mobileNumber.isEmpty ? '—' : player.mobileNumber),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButton<AppRole>(
                      value: player.role,
                      items: AppRole.values
                          .map(
                            (r) => DropdownMenuItem(value: r, child: Text(r.name)),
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
              );
            },
          );
        },
      ),
    );
  }
}
