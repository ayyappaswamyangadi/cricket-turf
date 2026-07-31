import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/text_styles.dart';
import '../../../../core/widgets/loading_overlay.dart';
import '../../../players/domain/entities/player.dart';
import '../../../players/presentation/providers/player_providers.dart';
import '../../domain/scoring_engine/models/ball_event.dart';
import '../../domain/scoring_engine/scoring_rule_violation.dart';
import '../providers/live_scoring_controller.dart';
import '../providers/live_scoring_view_state.dart';
import '../widgets/current_over_strip.dart';
import '../widgets/mvp_dialog.dart';
import '../widgets/outcome_button_grid.dart';
import '../widgets/wicket_dialog.dart';

class LiveScoringScreen extends ConsumerWidget {
  const LiveScoringScreen({required this.matchId, super.key});

  final String matchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final viewAsync = ref.watch(liveScoringControllerProvider(matchId));
    final playersAsync = ref.watch(activePlayersProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Live scoring'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (action) => _handleMenuAction(
              context,
              ref,
              action,
              viewAsync.valueOrNull?.inningsState.inningsNo ?? 1,
            ),
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'end_innings', child: Text('End innings')),
              PopupMenuItem(value: 'end_match', child: Text('End match')),
            ],
          ),
        ],
      ),
      body: viewAsync.when(
        loading: () => const LoadingOverlay(),
        error: (e, _) => ErrorState(message: '$e'),
        data: (view) => playersAsync.when(
          loading: () => const LoadingOverlay(),
          error: (e, _) => ErrorState(message: '$e'),
          data: (players) {
            final byId = {for (final p in players) p.id: p};
            if (view.needsOpeners) {
              return _OpenersStep(matchId: matchId, view: view, playersById: byId);
            }
            if (view.needsNewBowler) {
              return _NewBowlerStep(matchId: matchId, view: view, playersById: byId);
            }
            if (view.isInningsComplete) {
              return _InningsCompleteStep(matchId: matchId, view: view);
            }
            return _ScoringBoard(matchId: matchId, view: view, playersById: byId);
          },
        ),
      ),
    );
  }

  Future<void> _handleMenuAction(
    BuildContext context,
    WidgetRef ref,
    String action,
    int currentInningsNo,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(action == 'end_innings' ? 'End this innings?' : 'End the match?'),
        content: const Text('This cannot be undone from this screen.'),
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

    // Both paths can end up completing the whole match (end_match always
    // does; end_innings does too when we're already in innings 2) — turf
    // cost only splits if hours are captured in that same completing
    // write, so prompt for it whenever completion is possible.
    final endsMatch = action == 'end_match' || currentInningsNo == 2;
    num? turfHours;
    if (endsMatch) {
      if (!context.mounted) return;
      turfHours = await _promptTurfHours(context);
      if (turfHours == null) return; // umpire backed out
    }

    if (!context.mounted) return;
    final controller = ref.read(liveScoringControllerProvider(matchId).notifier);
    if (action == 'end_innings') {
      await controller.endInnings(turfHoursPlayed: turfHours);
    } else {
      await controller.endMatch(turfHoursPlayed: turfHours);
    }
    if (context.mounted) context.pop();
  }
}

/// Prompts for hours played (tap-only, 0.5h increments) so the turf cost
/// split (Cloud Function, see firebase/functions/src/lib/turfSplit.ts) has
/// something to divide. Returns null if the umpire cancels.
Future<num?> _promptTurfHours(BuildContext context) {
  return showDialog<num>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Hours played?'),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [1, 1.5, 2, 2.5, 3, 3.5, 4]
                .map(
                  (h) => ActionChip(
                    label: Text('${h}h'),
                    onPressed: () => Navigator.of(context).pop(h),
                  ),
                )
                .toList(),
          ),
        ),
        const SizedBox(height: 12),
      ],
    ),
  );
}

class _OpenersStep extends ConsumerStatefulWidget {
  const _OpenersStep({required this.matchId, required this.view, required this.playersById});

  final String matchId;
  final LiveScoringViewState view;
  final Map<String, Player> playersById;

  @override
  ConsumerState<_OpenersStep> createState() => _OpenersStepState();
}

class _OpenersStepState extends ConsumerState<_OpenersStep> {
  String? _striker;
  String? _nonStriker;

  @override
  Widget build(BuildContext context) {
    final battingPlayers = widget.view.battingPlayerIds
        .map((id) => widget.playersById[id])
        .whereType<Player>()
        .toList();

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Opening batsmen', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          _PlayerDropdown(
            label: 'On strike',
            players: battingPlayers.where((p) => p.id != _nonStriker).toList(),
            value: _striker,
            onChanged: (id) => setState(() => _striker = id),
          ),
          const SizedBox(height: 12),
          _PlayerDropdown(
            label: 'Non-striker',
            players: battingPlayers.where((p) => p.id != _striker).toList(),
            value: _nonStriker,
            onChanged: (id) => setState(() => _nonStriker = id),
          ),
          const Spacer(),
          FilledButton(
            onPressed: (_striker != null && _nonStriker != null)
                ? () => ref
                      .read(liveScoringControllerProvider(widget.matchId).notifier)
                      .setOpeners(strikerId: _striker!, nonStrikerId: _nonStriker!)
                : null,
            child: const Text('Confirm openers'),
          ),
        ],
      ),
    );
  }
}

class _NewBowlerStep extends ConsumerStatefulWidget {
  const _NewBowlerStep({required this.matchId, required this.view, required this.playersById});

  final String matchId;
  final LiveScoringViewState view;
  final Map<String, Player> playersById;

  @override
  ConsumerState<_NewBowlerStep> createState() => _NewBowlerStepState();
}

class _NewBowlerStepState extends ConsumerState<_NewBowlerStep> {
  String? _bowler;

  @override
  Widget build(BuildContext context) {
    final bowlingPlayers = widget.view.bowlingPlayerIds
        .map((id) => widget.playersById[id])
        .whereType<Player>()
        .toList();

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Next over — who bowls?', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          _PlayerDropdown(
            label: 'Bowler',
            players: bowlingPlayers,
            value: _bowler,
            onChanged: (id) => setState(() => _bowler = id),
          ),
          const Spacer(),
          FilledButton(
            onPressed: _bowler != null
                ? () => ref
                      .read(liveScoringControllerProvider(widget.matchId).notifier)
                      .setBowler(_bowler!)
                : null,
            child: const Text('Confirm bowler'),
          ),
        ],
      ),
    );
  }
}

class _InningsCompleteStep extends ConsumerWidget {
  const _InningsCompleteStep({required this.matchId, required this.view});

  final String matchId;
  final LiveScoringViewState view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = view.inningsState;
    final isSecondInnings = state.inningsNo == 2;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('Innings complete', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text('${state.runs}/${state.wickets} in ${state.overDisplay} overs'),
          const SizedBox(height: 32),
          FilledButton(
            onPressed: () async {
              num? turfHours;
              String? mvpPlayerId;
              if (isSecondInnings) {
                final playersAsync = ref.read(activePlayersProvider);
                final players = playersAsync.valueOrNull ?? const [];
                final matchPlayerIds = {
                  ...view.battingPlayerIds,
                  ...view.bowlingPlayerIds,
                };
                final matchPlayers =
                    players.where((p) => matchPlayerIds.contains(p.id)).toList();
                final mvp = await showMvpDialog(context, matchPlayers);
                mvpPlayerId = mvp?.id;

                if (!context.mounted) return;
                turfHours = await _promptTurfHours(context);
                if (turfHours == null) return; // umpire backed out
              }
              if (!context.mounted) return;
              await ref
                  .read(liveScoringControllerProvider(matchId).notifier)
                  .endInnings(turfHoursPlayed: turfHours, mvpPlayerId: mvpPlayerId);
              // After innings 1, stay on this screen — it re-renders into
              // the openers step for innings 2. After innings 2, the match
              // is complete, so leave the scoring screen.
              if (isSecondInnings && context.mounted) context.pop();
            },
            child: Text(isSecondInnings ? 'Finish match' : 'Start 2nd innings'),
          ),
        ],
      ),
    );
  }
}

class _ScoringBoard extends ConsumerWidget {
  const _ScoringBoard({required this.matchId, required this.view, required this.playersById});

  final String matchId;
  final LiveScoringViewState view;
  final Map<String, Player> playersById;

  Future<void> _handleOutcome(BuildContext context, WidgetRef ref, BallEvent event) async {
    try {
      final result = await ref
          .read(liveScoringControllerProvider(matchId).notifier)
          .recordOutcome(event);
      if (!context.mounted) return;
      if (result.overCompleted != null) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('End of over'),
            content: Text(
              '${result.overCompleted!.runs} runs, ${result.overCompleted!.wickets} wicket(s)',
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Next over'),
              ),
            ],
          ),
        );
      }
    } on ScoringRuleViolation catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _handleWicket(BuildContext context, WidgetRef ref) async {
    final state = view.inningsState;
    final striker = playersById[state.strikerId];
    final nonStriker = playersById[state.nonStrikerId];
    if (striker == null || nonStriker == null) return;

    final outIds = state.fallOfWickets.map((f) => f.playerOutId).toSet();
    final availableNewBatsmen = view.battingPlayerIds
        .where(
          (id) => id != state.strikerId && id != state.nonStrikerId && !outIds.contains(id),
        )
        .map((id) => playersById[id])
        .whereType<Player>()
        .toList();
    final bowlingTeamPlayers = view.bowlingPlayerIds
        .map((id) => playersById[id])
        .whereType<Player>()
        .toList();

    final result = await showWicketDialog(
      context,
      striker: striker,
      nonStriker: nonStriker,
      bowlingTeamPlayers: bowlingTeamPlayers,
      availableNewBatsmen: availableNewBatsmen,
    );
    if (result == null) return;
    if (!context.mounted) return;
    await _handleOutcome(
      context,
      ref,
      BallEvent.wicket(result.dismissal, runsOffBat: result.runsOffBat),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = view.inningsState;
    final striker = playersById[state.strikerId]?.displayName ?? '—';
    final nonStriker = playersById[state.nonStrikerId]?.displayName ?? '—';
    final bowler = playersById[state.currentBowlerId]?.displayName ?? '—';
    final currentOver = state.overs.isEmpty ? null : state.overs.last;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${state.runs}/${state.wickets}',
                  style: AppTextStyles.scoreDisplay,
                ),
                Text('Ov ${state.overDisplay}', style: Theme.of(context).textTheme.titleMedium),
              ],
            ),
            Text('CRR ${state.currentRunRate.toStringAsFixed(2)}'),
            if (state.target != null) ...[
              Text('Target ${state.target}'),
              Text(
                'Need ${state.requiredRuns} off ${state.ballsRemaining} balls '
                '(RRR ${state.requiredRunRate?.toStringAsFixed(2)})',
              ),
            ],
            const SizedBox(height: 12),
            Text('$striker* & $nonStriker  |  Bowler: $bowler'),
            const SizedBox(height: 12),
            if (currentOver != null) CurrentOverStrip(deliveries: currentOver.deliveries),
            const SizedBox(height: 16),
            Expanded(
              child: OutcomeButtonGrid(
                onOutcome: (event) => _handleOutcome(context, ref, event),
                onWicketTapped: () => _handleWicket(context, ref),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlayerDropdown extends StatelessWidget {
  const _PlayerDropdown({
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
    final validValue = players.any((p) => p.id == value) ? value : null;
    return DropdownButtonFormField<String>(
      initialValue: validValue,
      decoration: InputDecoration(labelText: label),
      items: players
          .map((p) => DropdownMenuItem(value: p.id, child: Text(p.displayName)))
          .toList(),
      onChanged: onChanged,
    );
  }
}
