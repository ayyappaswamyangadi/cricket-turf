import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/snack_bar_extensions.dart';
import '../providers/player_providers.dart';

/// Admin (or, from the create-match flow, whoever is creating the match)
/// adds a player who doesn't have — and never needs — an app account:
/// just a name kept on the roster for future matches. See
/// PlayerRepository.createPlayer's doc for why this doesn't require
/// signup. Shared between admin_players_screen.dart and
/// create_match_screen.dart so both add players the same way. Returns
/// the new player's id (so callers like create-match can pin them to
/// the top of the roster list), or null if cancelled/failed.
Future<String?> showAddPlayerDialog(BuildContext context, WidgetRef ref) async {
  final formKey = GlobalKey<FormState>();
  final nameController = TextEditingController();
  final nicknameController = TextEditingController();
  final mobileController = TextEditingController();

  final shouldCreate = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Add player'),
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: nameController,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Name'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Name is required' : null,
            ),
            TextFormField(
              controller: nicknameController,
              decoration: const InputDecoration(labelText: 'Nickname (optional)'),
            ),
            TextFormField(
              controller: mobileController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Mobile number (optional)'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (formKey.currentState!.validate()) {
              Navigator.of(dialogContext).pop(true);
            }
          },
          child: const Text('Add'),
        ),
      ],
    ),
  );

  if (shouldCreate != true) return null;

  final result = await ref.read(playerRepositoryProvider).createPlayer(
        name: nameController.text.trim(),
        nickname: nicknameController.text.trim(),
        mobileNumber: mobileController.text.trim(),
      );
  if (!context.mounted) return null;
  return result.when(
    ok: (id) {
      context.showSnack('${nameController.text.trim()} added.');
      return id;
    },
    err: (failure) {
      context.showSnack(failure.message);
      return null;
    },
  );
}
