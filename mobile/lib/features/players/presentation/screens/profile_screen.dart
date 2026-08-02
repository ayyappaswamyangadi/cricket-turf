import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/route_names.dart';
import '../../../../core/widgets/loading_overlay.dart';
import '../../../../core/widgets/snack_bar_extensions.dart';
import '../../../auth/domain/entities/app_role.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/entities/player.dart';
import '../providers/player_providers.dart';

final _usernamePattern = RegExp(r'^[a-zA-Z0-9_-]+$');

/// The signed-in player's own profile: name, nickname, mobile, career
/// stats, turf dues summary, and a link to full betting history.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playerAsync = ref.watch(currentPlayerProvider);
    final role = ref.watch(currentRoleProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Sign out',
            onPressed: () => ref.read(authControllerProvider.notifier).signOut(),
          ),
        ],
      ),
      body: playerAsync.when(
        loading: () => const LoadingOverlay(),
        error: (e, _) => ErrorState(message: '$e'),
        data: (player) {
          if (player == null) {
            return const Center(child: Text('Profile not found yet.'));
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _ProfileEditForm(player: player),
              const SizedBox(height: 24),
              _StatsSummary(player: player),
              if (role == AppRole.admin) ...[
                const SizedBox(height: 24),
                Text('Admin', style: Theme.of(context).textTheme.titleMedium),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.people_outline),
                  title: const Text('Manage players'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(RouteNames.adminPlayers),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _ProfileEditForm extends ConsumerStatefulWidget {
  const _ProfileEditForm({required this.player});

  final Player player;

  @override
  ConsumerState<_ProfileEditForm> createState() => _ProfileEditFormState();
}

class _ProfileEditFormState extends ConsumerState<_ProfileEditForm> {
  final _formKey = GlobalKey<FormState>();
  late final _nameController = TextEditingController(text: widget.player.name);
  late final _usernameController = TextEditingController(
    text: widget.player.nickname,
  );
  late final _mobileController = TextEditingController(
    text: widget.player.mobileNumber,
  );
  bool _saving = false;

  bool get _usernameLocked => widget.player.nickname.isNotEmpty;

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _mobileController.dispose();
    super.dispose();
  }

  String? _validateUsername(String? value) {
    if (_usernameLocked) return null; // read-only field, nothing to validate
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return null; // still optional
    if (trimmed.contains(' ')) return 'No spaces allowed';
    if (!_usernamePattern.hasMatch(trimmed)) {
      return 'Only letters, numbers, - and _ are allowed';
    }
    return null;
  }

  List<String> _suggestUsernames(String base) {
    final cleanedBase = base.isEmpty ? 'player' : base;
    final realName = _nameController.text.trim();
    final initials = realName.isEmpty
        ? ''
        : realName
              .split(RegExp(r'\s+'))
              .map((w) => w.isEmpty ? '' : w[0])
              .take(3)
              .join()
              .toLowerCase();
    final rand = Random();
    final suggestions = <String>{
      '$cleanedBase${rand.nextInt(90) + 10}',
      if (initials.isNotEmpty) '${cleanedBase}_$initials',
      '$cleanedBase${rand.nextInt(900) + 100}',
      '${cleanedBase}_${rand.nextInt(90) + 10}',
    };
    return suggestions.take(4).toList();
  }

  Future<void> _offerSuggestions(String takenUsername) async {
    final suggestions = _suggestUsernames(takenUsername.toLowerCase());
    if (!mounted) return;
    final picked = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('That username is taken'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Try one of these instead:'),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: suggestions
                  .map(
                    (s) => ActionChip(
                      label: Text(s),
                      onPressed: () => Navigator.of(context).pop(s),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Pick my own'),
          ),
        ],
      ),
    );
    if (picked != null) {
      setState(() => _usernameController.text = picked);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final newUsername = _usernameController.text.trim();
    final isClaimingUsername = !_usernameLocked && newUsername.isNotEmpty;

    if (isClaimingUsername) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Confirm your username'),
          content: Text(
            '"$newUsername" will be your permanent username — you\'ll see it '
            'everywhere you appear, and it cannot be changed later. Choose wisely.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    if (!mounted) return;

    setState(() => _saving = true);
    final result = isClaimingUsername
        ? await ref.read(playerRepositoryProvider).claimUsername(
              playerId: widget.player.id,
              username: newUsername,
              name: _nameController.text.trim(),
              mobileNumber: _mobileController.text.trim(),
            )
        : await ref.read(playerRepositoryProvider).updateProfile(
              playerId: widget.player.id,
              name: _nameController.text.trim(),
              nickname: widget.player.nickname,
              mobileNumber: _mobileController.text.trim(),
            );
    if (!mounted) return;
    setState(() => _saving = false);
    result.when(
      ok: (_) => context.showSnack('Profile saved'),
      err: (failure) {
        if (failure.message == 'Username already taken.') {
          _offerSuggestions(newUsername);
          return;
        }
        context.showSnack(failure.message);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _nameController,
            decoration: const InputDecoration(labelText: 'Name'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _usernameController,
            enabled: !_usernameLocked,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: _validateUsername,
            decoration: InputDecoration(
              labelText: 'Username',
              helperText: _usernameLocked
                  ? 'Permanent — set once and can\'t be changed.'
                  : 'Letters, numbers, - and _ only. No spaces.',
              helperMaxLines: 2,
              suffixIcon: const Tooltip(
                message:
                    'This is your username — you\'ll see it everywhere you '
                    'appear. Once created it cannot be changed, so choose wisely.',
                triggerMode: TooltipTriggerMode.tap,
                child: Icon(Icons.info_outline),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _mobileController,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Mobile number (optional)',
              helperText: 'Only used so an admin can reach you if needed.',
              helperMaxLines: 2,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save'),
          ),
        ],
      ),
    );
  }
}

class _StatsSummary extends StatelessWidget {
  const _StatsSummary({required this.player});

  final Player player;

  @override
  Widget build(BuildContext context) {
    final stats = player.stats;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Career stats', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            Wrap(
              spacing: 24,
              runSpacing: 12,
              children: [
                _Stat('Matches', '${stats.totalMatches}'),
                _Stat('Won', '${stats.matchesWon}'),
                _Stat('Runs', '${stats.runs}'),
                _Stat('Highest', '${stats.highestScore}'),
                _Stat('SR', stats.strikeRate.toStringAsFixed(1)),
                _Stat('Wickets', '${stats.wickets}'),
                _Stat('Economy', stats.economy.toStringAsFixed(1)),
                _Stat('Catches', '${stats.catches}'),
                _Stat('MVPs', '${stats.playerOfMatchCount}'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 80,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: Theme.of(context).textTheme.titleMedium),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}
