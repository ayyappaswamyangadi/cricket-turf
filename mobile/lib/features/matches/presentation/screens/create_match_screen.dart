import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/router/route_names.dart';
import '../../../../core/widgets/loading_overlay.dart';
import '../../../auth/domain/entities/app_role.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../players/domain/entities/player.dart';
import '../../../players/presentation/providers/player_providers.dart';
import '../../../turf/domain/entities/turf_venue.dart';
import '../../../turf/presentation/providers/turf_providers.dart';
import '../../domain/entities/new_match_input.dart';
import '../../domain/team_selection/team_selection_state.dart';
import '../providers/create_match_controller.dart';
import '../widgets/player_assignment_tile.dart';
import '../widgets/team_roles_section.dart';

class CreateMatchScreen extends ConsumerStatefulWidget {
  const CreateMatchScreen({super.key});

  @override
  ConsumerState<CreateMatchScreen> createState() => _CreateMatchScreenState();
}

class _CreateMatchScreenState extends ConsumerState<CreateMatchScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _venueController = TextEditingController();
  final _oversController = TextEditingController(text: '8');
  final _teamAName = TextEditingController(text: 'Team A');
  final _teamBName = TextEditingController(text: 'Team B');

  DateTime _date = DateTime.now();
  String? _turfId;
  String? _umpireId;
  TeamSelectionState _selection = const TeamSelectionState();

  @override
  void dispose() {
    _nameController.dispose();
    _venueController.dispose();
    _oversController.dispose();
    _teamAName.dispose();
    _teamBName.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _submit(List<Player> players) async {
    if (!_formKey.currentState!.validate()) return;
    if (_turfId == null) {
      _showError('Select a turf.');
      return;
    }
    if (_umpireId == null) {
      _showError('Assign an umpire.');
      return;
    }
    if (!_selection.isValid) {
      _showError(
        'Both teams need at least one player and a captain, vice captain, '
        'and wicket keeper.',
      );
      return;
    }

    final createdBy = ref.read(authStateProvider).valueOrNull?.uid;
    if (createdBy == null) return;

    final input = NewMatchInput(
      name: _nameController.text.trim(),
      date: _date,
      venue: _venueController.text.trim(),
      turfId: _turfId!,
      overs: int.parse(_oversController.text),
      umpireId: _umpireId!,
      teamAName: _teamAName.text.trim(),
      teamAPlayerIds: _selection.teamAPlayerIds.toList(),
      teamACaptainId: _selection.teamACaptainId!,
      teamAViceCaptainId: _selection.teamAViceCaptainId!,
      teamAWicketKeeperId: _selection.teamAWicketKeeperId!,
      teamBName: _teamBName.text.trim(),
      teamBPlayerIds: _selection.teamBPlayerIds.toList(),
      teamBCaptainId: _selection.teamBCaptainId!,
      teamBViceCaptainId: _selection.teamBViceCaptainId!,
      teamBWicketKeeperId: _selection.teamBWicketKeeperId!,
      createdBy: createdBy,
    );

    final matchId = await ref
        .read(createMatchControllerProvider.notifier)
        .submit(input);
    if (matchId != null && mounted) {
      context.go(RouteNames.matchDetailPath(matchId));
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final playersAsync = ref.watch(activePlayersProvider);
    final turfsAsync = ref.watch(turfsProvider);
    final createState = ref.watch(createMatchControllerProvider);

    ref.listen(createMatchControllerProvider, (previous, next) {
      final error = next.error;
      if (error is Failure) _showError(error.message);
    });

    return Scaffold(
      appBar: AppBar(title: const Text('New match')),
      body: playersAsync.when(
        loading: () => const LoadingOverlay(),
        error: (e, _) => ErrorState(message: '$e'),
        data: (players) {
          final eligibleUmpires = players
              .where((p) => p.role == AppRole.umpire || p.role == AppRole.admin)
              .toList();
          final teamAPlayers = players
              .where((p) => _selection.teamAPlayerIds.contains(p.id))
              .toList();
          final teamBPlayers = players
              .where((p) => _selection.teamBPlayerIds.contains(p.id))
              .toList();

          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Match name'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Date'),
                  subtitle: Text(
                    '${_date.year}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}',
                  ),
                  trailing: const Icon(Icons.calendar_today_outlined),
                  onTap: _pickDate,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _venueController,
                  decoration: const InputDecoration(labelText: 'Venue'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                turfsAsync.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => Text('Failed to load turfs: $e'),
                  data: (turfs) => _TurfDropdown(
                    turfs: turfs,
                    value: _turfId,
                    onChanged: (id) => setState(() => _turfId = id),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _oversController,
                  decoration: const InputDecoration(labelText: 'Overs'),
                  keyboardType: TextInputType.number,
                  validator: (v) {
                    final n = int.tryParse(v ?? '');
                    return (n == null || n <= 0) ? 'Enter a valid over count' : null;
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _umpireId,
                  decoration: const InputDecoration(labelText: 'Umpire'),
                  items: eligibleUmpires
                      .map(
                        (p) => DropdownMenuItem(
                          value: p.id,
                          child: Text(p.displayName),
                        ),
                      )
                      .toList(),
                  onChanged: (id) => setState(() => _umpireId = id),
                ),
                const SizedBox(height: 24),
                Text(
                  'Select players',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                ...players.map(
                  (p) => PlayerAssignmentTile(
                    player: p,
                    assignedSide: _selection.assignedSide(p.id),
                    onToggle: (side) =>
                        setState(() => _selection = _selection.toggle(p.id, side)),
                  ),
                ),
                const SizedBox(height: 24),
                Text('Team A', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                TeamRolesSection(
                  teamNameController: _teamAName,
                  teamPlayers: teamAPlayers,
                  captainId: _selection.teamACaptainId,
                  viceCaptainId: _selection.teamAViceCaptainId,
                  wicketKeeperId: _selection.teamAWicketKeeperId,
                  onCaptainChanged: (id) =>
                      setState(() => _selection = _selection.setCaptain('A', id)),
                  onViceCaptainChanged: (id) => setState(
                    () => _selection = _selection.setViceCaptain('A', id),
                  ),
                  onWicketKeeperChanged: (id) => setState(
                    () => _selection = _selection.setWicketKeeper('A', id),
                  ),
                ),
                const SizedBox(height: 24),
                Text('Team B', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                TeamRolesSection(
                  teamNameController: _teamBName,
                  teamPlayers: teamBPlayers,
                  captainId: _selection.teamBCaptainId,
                  viceCaptainId: _selection.teamBViceCaptainId,
                  wicketKeeperId: _selection.teamBWicketKeeperId,
                  onCaptainChanged: (id) =>
                      setState(() => _selection = _selection.setCaptain('B', id)),
                  onViceCaptainChanged: (id) => setState(
                    () => _selection = _selection.setViceCaptain('B', id),
                  ),
                  onWicketKeeperChanged: (id) => setState(
                    () => _selection = _selection.setWicketKeeper('B', id),
                  ),
                ),
                const SizedBox(height: 32),
                FilledButton(
                  onPressed: createState.isLoading
                      ? null
                      : () => _submit(players),
                  child: createState.isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Create match'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TurfDropdown extends StatelessWidget {
  const _TurfDropdown({
    required this.turfs,
    required this.value,
    required this.onChanged,
  });

  final List<TurfVenue> turfs;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      decoration: const InputDecoration(labelText: 'Turf'),
      items: turfs
          .map(
            (t) => DropdownMenuItem(
              value: t.id,
              child: Text('${t.name} (₹${t.ratePerHour}/hr)'),
            ),
          )
          .toList(),
      hint: turfs.isEmpty ? const Text('No turfs yet — add one in Turf tab') : null,
      onChanged: turfs.isEmpty ? null : onChanged,
    );
  }
}
