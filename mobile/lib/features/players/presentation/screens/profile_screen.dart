import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/route_names.dart';
import '../../../../core/widgets/loading_overlay.dart';
import '../../../auth/domain/entities/app_role.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/entities/player.dart';
import '../providers/player_providers.dart';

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
              const SizedBox(height: 24),
              _TurfSummary(player: player),
              const SizedBox(height: 24),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.casino_outlined),
                title: const Text('Betting history'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push(RouteNames.betting),
              ),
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
  late final _nameController = TextEditingController(text: widget.player.name);
  late final _nicknameController = TextEditingController(
    text: widget.player.nickname,
  );
  late final _mobileController = TextEditingController(
    text: widget.player.mobileNumber,
  );
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _nicknameController.dispose();
    _mobileController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final result = await ref
        .read(playerRepositoryProvider)
        .updateProfile(
          playerId: widget.player.id,
          name: _nameController.text.trim(),
          nickname: _nicknameController.text.trim(),
          mobileNumber: _mobileController.text.trim(),
        );
    if (!mounted) return;
    setState(() => _saving = false);
    result.when(
      ok: (_) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Profile saved'))),
      err: (failure) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(failure.message))),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _nameController,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _nicknameController,
          decoration: const InputDecoration(labelText: 'Nickname'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _mobileController,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: 'Mobile number'),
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

class _TurfSummary extends StatelessWidget {
  const _TurfSummary({required this.player});

  final Player player;

  @override
  Widget build(BuildContext context) {
    final turf = player.turf;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Turf dues', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            Wrap(
              spacing: 24,
              runSpacing: 12,
              children: [
                _Stat('Total due', '₹${turf.totalDue}'),
                _Stat('Paid', '₹${turf.totalPaid}'),
                _Stat('Pending', '₹${turf.pendingAmount}'),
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
