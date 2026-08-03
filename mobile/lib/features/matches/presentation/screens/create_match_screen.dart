import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/router/route_names.dart';
import '../../../../core/widgets/loading_overlay.dart';
import '../../../../core/widgets/snack_bar_extensions.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../players/domain/entities/player.dart';
import '../../../players/presentation/providers/player_providers.dart';
import '../../../turf/domain/entities/turf_venue.dart';
import '../../../turf/presentation/providers/turf_providers.dart';
import '../../../players/presentation/widgets/add_player_dialog.dart';
import '../../../players/presentation/widgets/complete_profile_dialog.dart';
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
  TeamSelectionState _selection = const TeamSelectionState();
  // Most-recently-added id first — lets newly created guest players show
  // up at the top of "Select players" instead of wherever they land
  // alphabetically.
  final List<String> _recentlyAddedPlayerIds = [];
  bool _profileCheckStarted = false;

  // Gate before a player can create a match: a name and permanent
  // username must be set first (both default to '' from the
  // onUserCreate auth trigger), same rule as the "Start toss" gate.
  Future<void> _ensureProfileComplete(Player player) async {
    if (_profileCheckStarted) return;
    _profileCheckStarted = true;
    final completed = await showCompleteProfileDialog(context, ref, player);
    if (!mounted) return;
    if (!completed) {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(RouteNames.home);
      }
    }
  }

  Future<void> _addPlayer() async {
    final id = await showAddPlayerDialog(context, ref);
    if (id != null) {
      setState(() => _recentlyAddedPlayerIds.insert(0, id));
    }
  }

  List<Player> _orderedForDisplay(List<Player> players) {
    final byId = {for (final p in players) p.id: p};
    final ordered = <Player>[
      for (final id in _recentlyAddedPlayerIds)
        if (byId[id] != null) byId[id]!,
    ];
    final remaining = players.where((p) => !_recentlyAddedPlayerIds.contains(p.id));
    return [...ordered, ...remaining];
  }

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
    if (!_selection.isValid) {
      _showError('Both teams need at least one player and a captain.');
      return;
    }
    if (!_selection.hasEqualTeamSizes) {
      _showError('Both teams must have the same number of players.');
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
      teamAName: _teamAName.text.trim(),
      teamAPlayerIds: _selection.teamAPlayerIds.toList(),
      teamACaptainId: _selection.teamACaptainId!,
      teamAViceCaptainId: _selection.teamAViceCaptainId,
      teamAWicketKeeperId: _selection.teamAWicketKeeperId,
      teamBName: _teamBName.text.trim(),
      teamBPlayerIds: _selection.teamBPlayerIds.toList(),
      teamBCaptainId: _selection.teamBCaptainId!,
      teamBViceCaptainId: _selection.teamBViceCaptainId,
      teamBWicketKeeperId: _selection.teamBWicketKeeperId,
      createdBy: createdBy,
    );

    final matchId = await ref
        .read(createMatchControllerProvider.notifier)
        .submit(input);
    if (matchId != null && mounted) {
      // pushReplacement, not go — keeps whatever screen this was pushed
      // from (matches list / home) as the back target instead of
      // clearing the whole nav stack.
      context.pushReplacement(RouteNames.matchDetailPath(matchId));
    }
  }

  void _showError(String message) {
    context.showSnack(message);
  }

  @override
  Widget build(BuildContext context) {
    final playersAsync = ref.watch(activePlayersProvider);
    final turfsAsync = ref.watch(turfsProvider);
    final createState = ref.watch(createMatchControllerProvider);
    final currentPlayer = ref.watch(currentPlayerProvider).valueOrNull;

    ref.listen(createMatchControllerProvider, (previous, next) {
      final error = next.error;
      if (error is Failure) _showError(error.message);
    });

    if (currentPlayer != null &&
        !currentPlayer.isProfileComplete &&
        !_profileCheckStarted) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _ensureProfileComplete(currentPlayer));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('New match')),
      body: playersAsync.when(
        loading: () => const LoadingOverlay(),
        error: (e, _) => ErrorState(message: '$e'),
        data: (players) {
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
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Select players',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    TextButton.icon(
                      onPressed: _addPlayer,
                      icon: const Icon(Icons.person_add_outlined),
                      label: const Text('Add player'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _PlayerSelectionTabs(
                  allPlayers: _orderedForDisplay(players),
                  teamAPlayers: teamAPlayers,
                  teamBPlayers: teamBPlayers,
                  assignedSide: _selection.assignedSide,
                  onToggle: (playerId, side) =>
                      setState(() => _selection = _selection.toggle(playerId, side)),
                ),
                const SizedBox(height: 24),
                Text('Team A', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                TeamRolesSection(
                  teamNameController: _teamAName,
                  teamPlayers: teamAPlayers,
                  captainId: _selection.teamACaptainId,
                  onCaptainChanged: (id) =>
                      setState(() => _selection = _selection.setCaptain('A', id)),
                ),
                const SizedBox(height: 24),
                Text('Team B', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                TeamRolesSection(
                  teamNameController: _teamBName,
                  teamPlayers: teamBPlayers,
                  captainId: _selection.teamBCaptainId,
                  onCaptainChanged: (id) =>
                      setState(() => _selection = _selection.setCaptain('B', id)),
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

/// "All" (every active player, newly-added ones pinned to the top) plus
/// one tab per team, so reviewing who's on which side doesn't mean
/// scrolling through the full roster. Add/remove both work from any tab
/// via the same PlayerAssignmentTile (its A/B chips and the X button
/// that appears once assigned).
class _PlayerSelectionTabs extends StatelessWidget {
  const _PlayerSelectionTabs({
    required this.allPlayers,
    required this.teamAPlayers,
    required this.teamBPlayers,
    required this.assignedSide,
    required this.onToggle,
  });

  final List<Player> allPlayers;
  final List<Player> teamAPlayers;
  final List<Player> teamBPlayers;
  final String? Function(String playerId) assignedSide;
  final void Function(String playerId, String side) onToggle;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 360,
      child: DefaultTabController(
        length: 3,
        child: Column(
          children: [
            TabBar(
              tabs: [
                const Tab(text: 'All'),
                Tab(text: 'Team A (${teamAPlayers.length})'),
                Tab(text: 'Team B (${teamBPlayers.length})'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _PlayerList(
                    players: allPlayers,
                    assignedSide: assignedSide,
                    onToggle: onToggle,
                  ),
                  _PlayerList(
                    players: teamAPlayers,
                    assignedSide: assignedSide,
                    onToggle: onToggle,
                  ),
                  _PlayerList(
                    players: teamBPlayers,
                    assignedSide: assignedSide,
                    onToggle: onToggle,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlayerList extends StatelessWidget {
  const _PlayerList({
    required this.players,
    required this.assignedSide,
    required this.onToggle,
  });

  final List<Player> players;
  final String? Function(String playerId) assignedSide;
  final void Function(String playerId, String side) onToggle;

  @override
  Widget build(BuildContext context) {
    if (players.isEmpty) {
      return const Center(child: Text('No players here yet.'));
    }
    return ListView.builder(
      itemCount: players.length,
      itemBuilder: (context, index) {
        final p = players[index];
        return PlayerAssignmentTile(
          player: p,
          assignedSide: assignedSide(p.id),
          onToggle: (side) => onToggle(p.id, side),
        );
      },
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
