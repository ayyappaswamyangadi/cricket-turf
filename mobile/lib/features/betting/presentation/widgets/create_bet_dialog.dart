import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../players/domain/entities/player.dart';
import '../../domain/entities/bet_participant.dart';
import '../providers/bet_providers.dart';

/// Admin picks a stake amount, then taps each participating player onto
/// Team A or Team B (their pick, not their playing side) — checkbox/chip
/// selection, no typing beyond the amount.
Future<void> showCreateBetDialog(
  BuildContext context,
  WidgetRef ref, {
  required String matchId,
  required List<Player> matchPlayers,
  required String teamAName,
  required String teamBName,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => _CreateBetDialog(
      matchId: matchId,
      matchPlayers: matchPlayers,
      teamAName: teamAName,
      teamBName: teamBName,
    ),
  );
}

class _CreateBetDialog extends ConsumerStatefulWidget {
  const _CreateBetDialog({
    required this.matchId,
    required this.matchPlayers,
    required this.teamAName,
    required this.teamBName,
  });

  final String matchId;
  final List<Player> matchPlayers;
  final String teamAName;
  final String teamBName;

  @override
  ConsumerState<_CreateBetDialog> createState() => _CreateBetDialogState();
}

class _CreateBetDialogState extends ConsumerState<_CreateBetDialog> {
  final _amountController = TextEditingController(text: '100');
  final Map<String, String> _picks = {}; // playerId -> "A" | "B"
  bool _submitting = false;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amount = num.tryParse(_amountController.text);
    if (amount == null || amount <= 0 || _picks.length < 2) return;
    setState(() => _submitting = true);

    final createdBy = ref.read(authStateProvider).valueOrNull?.uid;
    if (createdBy == null) return;

    final participants = _picks.entries
        .map((e) => BetParticipant(playerId: e.key, teamPicked: e.value))
        .toList();

    final result = await ref
        .read(betRepositoryProvider)
        .createBet(
          matchId: widget.matchId,
          amountPerPlayer: amount,
          participants: participants,
          createdBy: createdBy,
        );

    if (!mounted) return;
    setState(() => _submitting = false);
    result.when(
      ok: (_) => Navigator.of(context).pop(),
      err: (failure) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(failure.message))),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Create bet'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Amount per player (₹)'),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 320,
              child: ListView(
                shrinkWrap: true,
                children: widget.matchPlayers
                    .map(
                      (p) => ListTile(
                        title: Text(p.displayName),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ChoiceChip(
                              label: Text(widget.teamAName),
                              selected: _picks[p.id] == 'A',
                              onSelected: (_) => setState(() => _picks[p.id] = 'A'),
                            ),
                            const SizedBox(width: 8),
                            ChoiceChip(
                              label: Text(widget.teamBName),
                              selected: _picks[p.id] == 'B',
                              onSelected: (_) => setState(() => _picks[p.id] = 'B'),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: const Text('Create'),
        ),
      ],
    );
  }
}
