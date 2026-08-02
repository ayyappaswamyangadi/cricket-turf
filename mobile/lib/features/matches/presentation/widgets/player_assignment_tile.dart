import 'package:flutter/material.dart';

import '../../../players/domain/entities/player.dart';

/// One player's row in the create-match team-selection list: their name
/// plus two toggle chips for "put on Team A" / "put on Team B". Checkbox-
/// style selection per the product spec (the alternative, drag-and-drop,
/// was not built for v1 — see the architecture plan's M4 note).
class PlayerAssignmentTile extends StatelessWidget {
  const PlayerAssignmentTile({
    required this.player,
    required this.assignedSide,
    required this.onToggle,
    super.key,
  });

  final Player player;

  /// 'A', 'B', or null.
  final String? assignedSide;
  final void Function(String side) onToggle;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: CircleAvatar(
        backgroundImage:
            player.photoUrl != null ? NetworkImage(player.photoUrl!) : null,
        child: player.photoUrl == null
            ? Text(player.displayName.isNotEmpty ? player.displayName[0] : '?')
            : null,
      ),
      title: Text(player.displayName),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ChoiceChip(
            label: const Text('A'),
            selected: assignedSide == 'A',
            onSelected: (_) => onToggle('A'),
          ),
          const SizedBox(width: 8),
          ChoiceChip(
            label: const Text('B'),
            selected: assignedSide == 'B',
            onSelected: (_) => onToggle('B'),
          ),
          // Tapping the same side's chip again also removes them (checkbox
          // toggle semantics) — this is just a more obvious affordance for
          // the same action once someone's actually assigned.
          if (assignedSide != null) ...[
            const SizedBox(width: 4),
            IconButton(
              icon: const Icon(Icons.close),
              tooltip: 'Remove from team',
              onPressed: () => onToggle(assignedSide!),
            ),
          ],
        ],
      ),
    );
  }
}
