import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/player.dart';
import '../providers/player_providers.dart';

final _usernamePattern = RegExp(r'^[a-zA-Z0-9_-]+$');

/// Mandatory gate before starting a match: prompts for whichever of
/// name/username is still unset. Reuses the same claimUsername/
/// updateProfile paths as ProfileScreen. Returns true once saved, false
/// if the player backs out.
Future<bool> showCompleteProfileDialog(
  BuildContext context,
  WidgetRef ref,
  Player player,
) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) => _CompleteProfileDialog(player: player),
  );
  return result ?? false;
}

class _CompleteProfileDialog extends ConsumerStatefulWidget {
  const _CompleteProfileDialog({required this.player});

  final Player player;

  @override
  ConsumerState<_CompleteProfileDialog> createState() => _CompleteProfileDialogState();
}

class _CompleteProfileDialogState extends ConsumerState<_CompleteProfileDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _nameController = TextEditingController(text: widget.player.name);
  late final _usernameController = TextEditingController(text: widget.player.nickname);
  bool _saving = false;
  String? _error;

  bool get _needsName => widget.player.name.trim().isEmpty;
  bool get _needsUsername => widget.player.nickname.trim().isEmpty;

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    super.dispose();
  }

  String? _validateName(String? value) {
    if (!_needsName) return null;
    if ((value ?? '').trim().isEmpty) return 'Name is required.';
    return null;
  }

  String? _validateUsername(String? value) {
    if (!_needsUsername) return null;
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return 'Username is required.';
    if (trimmed.contains(' ')) return 'No spaces allowed';
    if (!_usernamePattern.hasMatch(trimmed)) {
      return 'Only letters, numbers, - and _ are allowed';
    }
    return null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    final name = _nameController.text.trim();
    final username = _usernameController.text.trim();

    final result = _needsUsername
        ? await ref.read(playerRepositoryProvider).claimUsername(
              playerId: widget.player.id,
              username: username,
              name: name,
              mobileNumber: widget.player.mobileNumber,
            )
        : await ref.read(playerRepositoryProvider).updateProfile(
              playerId: widget.player.id,
              name: name,
              nickname: widget.player.nickname,
              mobileNumber: widget.player.mobileNumber,
            );

    if (!mounted) return;
    result.when(
      ok: (_) => Navigator.of(context).pop(true),
      err: (failure) => setState(() {
        _saving = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Complete your profile'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Add your name and a permanent username before starting a match.'),
            const SizedBox(height: 16),
            if (_error != null) ...[
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              const SizedBox(height: 12),
            ],
            if (_needsName) ...[
              TextFormField(
                controller: _nameController,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: _validateName,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              const SizedBox(height: 12),
            ],
            if (_needsUsername)
              TextFormField(
                controller: _usernameController,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: _validateUsername,
                decoration: const InputDecoration(
                  labelText: 'Username',
                  helperText: 'Letters, numbers, - and _ only. No spaces. Permanent once set.',
                  helperMaxLines: 2,
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Save & continue'),
        ),
      ],
    );
  }
}
