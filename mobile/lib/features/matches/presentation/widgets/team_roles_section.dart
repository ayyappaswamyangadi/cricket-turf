import 'package:flutter/material.dart';

import '../../../players/domain/entities/player.dart';

/// Team name + captain picker for one team, scoped to only that team's
/// currently-selected players (per shared/firestore-schema.md's `teams`
/// collection). Vice-captain/wicket-keeper are no longer collected here —
/// still tracked in TeamSelectionState for later, just not required at
/// match creation.
class TeamRolesSection extends StatelessWidget {
  const TeamRolesSection({
    required this.teamNameController,
    required this.teamPlayers,
    required this.captainId,
    required this.onCaptainChanged,
    super.key,
  });

  final TextEditingController teamNameController;
  final List<Player> teamPlayers;
  final String? captainId;
  final ValueChanged<String?> onCaptainChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: teamNameController,
          decoration: const InputDecoration(labelText: 'Team name'),
        ),
        const SizedBox(height: 12),
        _RoleDropdown(
          label: 'Captain',
          players: teamPlayers,
          value: captainId,
          onChanged: onCaptainChanged,
        ),
      ],
    );
  }
}

class _RoleDropdown extends StatelessWidget {
  const _RoleDropdown({
    required this.label,
    required this.players,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final List<Player> players;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    // Guard against a stale value if the roster changed underneath us.
    final validValue = players.any((p) => p.id == value) ? value : null;
    return DropdownButtonFormField<String>(
      key: ValueKey('$label-${players.length}'),
      initialValue: validValue,
      decoration: InputDecoration(labelText: label),
      items: players
          .map(
            (p) => DropdownMenuItem(value: p.id, child: Text(p.displayName)),
          )
          .toList(),
      onChanged: players.isEmpty ? null : onChanged,
      hint: players.isEmpty ? const Text('Select players first') : null,
    );
  }
}
