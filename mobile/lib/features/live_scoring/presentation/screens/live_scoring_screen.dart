import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/route_names.dart';
import '../../../../core/theme/text_styles.dart';
import '../../../../core/widgets/loading_overlay.dart';
import '../../../../core/widgets/snack_bar_extensions.dart';
import '../../../auth/domain/entities/app_role.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../matches/presentation/providers/match_providers.dart';
import '../../../players/domain/entities/player.dart';
import '../../../players/presentation/providers/player_providers.dart';
import '../../../scoreboard/domain/entities/batting_entry.dart';
import '../../../scoreboard/domain/entities/bowling_entry.dart';
import '../../../scoreboard/domain/scorecard_calculator.dart';
import '../../../scoreboard/presentation/widgets/batting_scorecard_table.dart';
import '../../../scoreboard/presentation/widgets/bowling_figures_table.dart';
import '../../../teams/presentation/providers/team_providers.dart';
import '../../domain/scoring_engine/models/ball_event.dart';
import '../../domain/scoring_engine/models/innings_state.dart';
import '../../domain/scoring_engine/models/recorded_delivery.dart';
import '../../domain/scoring_engine/scoring_rule_violation.dart';
import '../providers/live_scoring_controller.dart';
import '../providers/live_scoring_view_state.dart';
import '../widgets/current_over_strip.dart';
import '../widgets/outcome_button_grid.dart';
import '../widgets/retire_batsman_dialog.dart';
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
          IconButton(
            icon: const Icon(Icons.scoreboard_outlined),
            tooltip: 'View scorecard',
            onPressed: () => context.push(RouteNames.scoreboardPath(matchId)),
          ),
          PopupMenuButton<String>(
            onSelected: (action) {
              if (action == 'transfer_umpire') {
                _transferUmpire(context, ref);
              } else {
                _handleMenuAction(
                  context,
                  ref,
                  action,
                  viewAsync.valueOrNull?.inningsState.inningsNo ?? 1,
                );
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'transfer_umpire', child: Text('Transfer umpiring')),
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
            // isInningsComplete must be checked first: when the last
            // available batsman is out with no replacement left,
            // strikerId becomes null too (see ScoringEngine's rotation),
            // which would otherwise be mistaken for "needs openers" and
            // wrongly prompt to pick two new batsmen instead of ending
            // the innings.
            if (view.isInningsComplete) {
              return _InningsCompleteStep(matchId: matchId, view: view);
            }
            if (view.needsOpeners) {
              return _OpenersStep(matchId: matchId, view: view, playersById: byId);
            }
            if (view.needsNewBowler) {
              return _NewBowlerStep(matchId: matchId, view: view, playersById: byId);
            }
            return _ScoringBoard(matchId: matchId, view: view, playersById: byId);
          },
        ),
      ),
    );
  }

  /// Same handoff as match_detail_screen.dart's version, just reachable
  /// without leaving the scoring flow — the umpire mid-1st/2nd-innings
  /// is exactly when a handoff is most likely to be needed.
  Future<void> _transferUmpire(BuildContext context, WidgetRef ref) async {
    final currentUid = ref.read(authStateProvider).valueOrNull?.uid;
    if (currentUid == null) return;
    final match = await ref.read(matchProvider(matchId).future);
    if (match == null) return;
    if (!context.mounted) return;

    final players = ref.read(activePlayersProvider).valueOrNull ?? const [];
    final candidates = players
        .where(
          (p) => match.playerIds.contains(p.id) && p.id != match.umpireId && !p.isGuest,
        )
        .toList();
    if (candidates.isEmpty) {
      context.showSnack('No other match players to hand umpiring to.');
      return;
    }

    final selected = await showDialog<Player>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Transfer umpiring to'),
        children: candidates
            .map(
              (p) => SimpleDialogOption(
                onPressed: () => Navigator.of(context).pop(p),
                child: Text(p.displayName),
              ),
            )
            .toList(),
      ),
    );
    if (selected == null) return;
    if (!context.mounted) return;

    final result = await ref.read(matchRepositoryProvider).transferUmpire(
          matchId: matchId,
          newUmpireId: selected.id,
          transferredBy: currentUid,
        );
    if (!context.mounted) return;
    result.when(
      ok: (_) => context.showSnack('${selected.displayName} is now umpiring this match.'),
      err: (failure) => context.showSnack(failure.message),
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
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      ),
    );

    try {
      final controller = ref.read(liveScoringControllerProvider(matchId).notifier);
      if (action == 'end_innings') {
        await controller.endInnings(turfHoursPlayed: turfHours);
      } else {
        await controller.endMatch(turfHoursPlayed: turfHours);
      }
      if (!context.mounted) return;
      Navigator.of(context).pop(); // dismiss the loading dialog
      // Not every path here got here via a push, so there isn't always a
      // previous route to pop back to.
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(RouteNames.matchDetailPath(matchId));
      }
    } catch (e) {
      if (!context.mounted) return;
      Navigator.of(context).pop(); // dismiss the loading dialog
      context.showSnack('Failed to complete: $e');
    }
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
  String? _umpire;
  bool _submitting = false;

  @override
  Widget build(BuildContext context) {
    final battingPlayers = widget.view.battingPlayerIds
        .map((id) => widget.playersById[id])
        .whereType<Player>()
        .toList();
    final match = ref.watch(matchProvider(widget.matchId)).valueOrNull;
    // Umpire is picked exactly once, here, at whichever openers step gets
    // there first (innings 1 normally) — see firestore.rules' matches
    // update rule for why this is only possible while umpireId is null.
    // Match.fromMap turns Firestore's null umpireId into '' (its
    // not-yet-assigned sentinel — see that constructor), so check against
    // that, not null.
    final needsUmpire = match != null && match.umpireId.isEmpty;
    if (needsUmpire && _umpire == null) {
      final currentUid = ref.read(authStateProvider).valueOrNull?.uid;
      if (currentUid != null && widget.playersById.containsKey(currentUid)) {
        _umpire = currentUid;
      }
    }
    final eligibleUmpires = widget.playersById.values.where((p) => !p.isGuest).toList();

    Future<void> confirm() async {
      if (_striker == null || _nonStriker == null) return;
      if (needsUmpire && _umpire == null) return;
      setState(() => _submitting = true);
      if (needsUmpire) {
        final currentUid = ref.read(authStateProvider).valueOrNull?.uid;
        if (currentUid == null) return;
        final result = await ref.read(matchRepositoryProvider).transferUmpire(
              matchId: widget.matchId,
              newUmpireId: _umpire!,
              transferredBy: currentUid,
              isInitial: true,
            );
        if (!mounted) return;
        final failed = result.when(ok: (_) => false, err: (failure) {
          setState(() => _submitting = false);
          context.showSnack(failure.message);
          return true;
        });
        if (failed) return;
      }
      if (!mounted) return;
      ref
          .read(liveScoringControllerProvider(widget.matchId).notifier)
          .setOpeners(strikerId: _striker!, nonStrikerId: _nonStriker!);
      if (mounted) setState(() => _submitting = false);
    }

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (needsUmpire) ...[
            Text('Umpire', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            _PlayerDropdown(
              label: 'Umpiring this match',
              players: eligibleUmpires,
              value: _umpire,
              onChanged: (id) => setState(() => _umpire = id),
            ),
            const SizedBox(height: 24),
          ],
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
            onPressed:
                (_striker != null &&
                        _nonStriker != null &&
                        (!needsUmpire || _umpire != null) &&
                        !_submitting)
                    ? confirm
                    : null,
            child: _submitting
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Confirm openers'),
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

class _InningsCompleteStep extends ConsumerStatefulWidget {
  const _InningsCompleteStep({required this.matchId, required this.view});

  final String matchId;
  final LiveScoringViewState view;

  @override
  ConsumerState<_InningsCompleteStep> createState() => _InningsCompleteStepState();
}

class _InningsCompleteStepState extends ConsumerState<_InningsCompleteStep> {
  bool _submitting = false;

  Future<void> _finish() async {
    final state = widget.view.inningsState;
    final isSecondInnings = state.inningsNo == 2;

    num? turfHours;
    if (isSecondInnings) {
      turfHours = await _promptTurfHours(context);
      if (turfHours == null) return; // umpire backed out
    }

    if (!mounted) return;
    setState(() => _submitting = true);
    try {
      await ref
          .read(liveScoringControllerProvider(widget.matchId).notifier)
          .endInnings(turfHoursPlayed: turfHours);
      if (!mounted) return;
      // After innings 1, stay on this screen — it re-renders into the
      // openers step for innings 2. After innings 2, the match is
      // complete, so confirm the result before leaving the scoring
      // screen — otherwise it flashes by as the screen navigates away.
      if (isSecondInnings && mounted) {
        final outcome = _secondInningsOutcome(state);
        if (outcome != null) {
          await showDialog<void>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Match result'),
              content: Text(outcome),
              actions: [
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('OK'),
                ),
              ],
            ),
          );
        }
        if (!mounted) return;
        // Not every path here got here via a push (e.g. reopening a
        // match already mid-second-innings), so there isn't always a
        // previous route to pop back to — go to the match detail
        // screen directly instead of assuming one.
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(RouteNames.matchDetailPath(widget.matchId));
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      context.showSnack('Failed to finish: $e');
    }
  }

  String _completionReason(InningsState state) {
    if (state.isAllOut) return 'All out';
    if (state.isChaseComplete) return 'Target reached';
    return 'Overs completed';
  }

  /// Both innings' scores are already known client-side at this point
  /// (target = first innings' runs + 1) — no need to wait on the
  /// server's async result computation just to say who's ahead.
  String? _secondInningsOutcome(InningsState state) {
    final target = state.target;
    if (target == null) return null;
    final firstInningsRuns = target - 1;
    if (state.runs > firstInningsRuns) {
      final wicketsLeft = state.maxWickets - state.wickets;
      return 'Chase successful — won by $wicketsLeft wicket${wicketsLeft == 1 ? '' : 's'} '
          '(target was $target)';
    }
    if (state.runs < firstInningsRuns) {
      final short = firstInningsRuns - state.runs;
      return 'Target not reached — fell short by $short run${short == 1 ? '' : 's'} '
          '(target was $target)';
    }
    return 'Scores level — match tied';
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.view.inningsState;
    final isSecondInnings = state.inningsNo == 2;
    final battingEntries = ScorecardCalculator.battingScorecard(state.deliveries);
    final bowlingEntries = ScorecardCalculator.bowlingFigures(state.deliveries);
    final matchAsync = ref.watch(matchProvider(widget.matchId));
    final playersAsync = ref.watch(activePlayersProvider);
    final secondInningsOutcome = isSecondInnings ? _secondInningsOutcome(state) : null;

    return matchAsync.when(
      loading: () => const LoadingOverlay(),
      error: (e, _) => ErrorState(message: '$e'),
      data: (match) {
        if (match == null) return const Center(child: Text('Match not found.'));
        final battingTeamId = state.inningsNo == 1
            ? match.battingFirstTeamId!
            : (match.battingFirstTeamId == match.teamAId ? match.teamBId : match.teamAId);
        final battingTeam = ref.watch(teamProvider(battingTeamId));

        return playersAsync.when(
          loading: () => const LoadingOverlay(),
          error: (e, _) => ErrorState(message: '$e'),
          data: (players) {
            final byId = {for (final p in players) p.id: p};
            return ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text('Innings complete', style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 4),
                Text(
                  _completionReason(state),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 8),
                battingTeam.when(
                  data: (t) => Text(
                    '${t?.name ?? ''}  ${state.runs}/${state.wickets}  '
                    '(${state.overDisplay} ov)',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  loading: () => Text('${state.runs}/${state.wickets} (${state.overDisplay} ov)'),
                  error: (e, _) =>
                      Text('${state.runs}/${state.wickets} (${state.overDisplay} ov)'),
                ),
                if (secondInningsOutcome != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    secondInningsOutcome,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
                const SizedBox(height: 24),
                Text('Batting', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                BattingScorecardTable(entries: battingEntries, playersById: byId),
                const SizedBox(height: 24),
                Text('Bowling', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                BowlingFiguresTable(entries: bowlingEntries, playersById: byId),
                const SizedBox(height: 32),
                FilledButton(
                  onPressed: _submitting ? null : _finish,
                  child: _submitting
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(isSecondInnings ? 'Finish match' : 'Start 2nd innings'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _ScoringBoard extends ConsumerWidget {
  const _ScoringBoard({required this.matchId, required this.view, required this.playersById});

  final String matchId;
  final LiveScoringViewState view;
  final Map<String, Player> playersById;

  BattingEntry? _findBatting(List<BattingEntry> entries, String? playerId) {
    if (playerId == null) return null;
    for (final e in entries) {
      if (e.playerId == playerId) return e;
    }
    return null;
  }

  BowlingEntry? _findBowling(List<BowlingEntry> entries, String? playerId) {
    if (playerId == null) return null;
    for (final e in entries) {
      if (e.playerId == playerId) return e;
    }
    return null;
  }

  Future<void> _handleOutcome(BuildContext context, WidgetRef ref, BallEvent event) async {
    try {
      final result = await ref
          .read(liveScoringControllerProvider(matchId).notifier)
          .recordOutcome(event);
      if (!context.mounted) return;
      if (result.overCompleted != null) {
        // Read fresh state after the write, not the `view` this widget
        // was built with — that's now one delivery stale.
        final freshState =
            ref.read(liveScoringControllerProvider(matchId)).valueOrNull?.inningsState;
        final battingEntries = freshState == null
            ? const <BattingEntry>[]
            : ScorecardCalculator.battingScorecard(freshState.deliveries);
        final bowlingEntries = freshState == null
            ? const <BowlingEntry>[]
            : ScorecardCalculator.bowlingFigures(freshState.deliveries);
        final bowlerEntry = _findBowling(bowlingEntries, result.overCompleted!.bowlerId);
        final strikerEntry = _findBatting(battingEntries, freshState?.strikerId);
        final nonStrikerEntry = _findBatting(battingEntries, freshState?.nonStrikerId);
        String nameOf(String? id) => id == null ? '' : (playersById[id]?.displayName ?? id);

        if (!context.mounted) return;
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('End of over'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'This over: ${result.overCompleted!.runs} runs, '
                  '${result.overCompleted!.wickets} wicket(s)',
                ),
                if (freshState != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    '${freshState.runs}/${freshState.wickets} '
                    '(${freshState.overDisplay} ov)',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
                if (bowlerEntry != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    '${nameOf(bowlerEntry.playerId)}: ${bowlerEntry.oversDisplay}-'
                    '${bowlerEntry.runsConceded}-${bowlerEntry.wickets}',
                  ),
                ],
                if (strikerEntry != null)
                  Text('${nameOf(strikerEntry.playerId)}*: ${strikerEntry.runs} '
                      '(${strikerEntry.ballsFaced})'),
                if (nonStrikerEntry != null)
                  Text('${nameOf(nonStrikerEntry.playerId)}: ${nonStrikerEntry.runs} '
                      '(${nonStrikerEntry.ballsFaced})'),
              ],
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
        context.showSnack(e.message);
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

  /// Injury/emergency substitution — doesn't cost a wicket or a ball, see
  /// [LiveScoringController.substituteBatsman].
  Future<void> _handleRetire(BuildContext context, WidgetRef ref) async {
    final state = view.inningsState;
    final striker = playersById[state.strikerId];
    final nonStriker = playersById[state.nonStrikerId];
    if (striker == null || nonStriker == null) return;

    final outIds = state.fallOfWickets.map((f) => f.playerOutId).toSet();
    final availableReplacements = view.battingPlayerIds
        .where(
          (id) => id != state.strikerId && id != state.nonStrikerId && !outIds.contains(id),
        )
        .map((id) => playersById[id])
        .whereType<Player>()
        .toList();

    if (availableReplacements.isEmpty) {
      context.showSnack('No other players available to substitute in.');
      return;
    }

    final result = await showRetireBatsmanDialog(
      context,
      striker: striker,
      nonStriker: nonStriker,
      availableReplacements: availableReplacements,
    );
    if (result == null) return;

    ref
        .read(liveScoringControllerProvider(matchId).notifier)
        .substituteBatsman(outgoingId: result.outgoingId, incomingId: result.incomingId);
    if (!context.mounted) return;
    context.showSnack(
      '${playersById[result.incomingId]?.displayName ?? 'Player'} is now batting.',
    );
  }

  /// Fixes a mis-tapped run count on a ball earlier in the *current*
  /// over — anyone who can score this match can do this (only the
  /// current over is ever shown here); editing an earlier over needs
  /// admin, from the scoreboard's ball-by-ball view instead.
  Future<void> _handleEditBall(
    BuildContext context,
    WidgetRef ref,
    RecordedDelivery delivery,
  ) async {
    final isAdmin = ref.read(authStateProvider).valueOrNull?.role == AppRole.admin;
    final newRuns = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text('Correct ${delivery.overBallLabel}\'s runs'),
        children: [0, 1, 2, 3, 4, 6]
            .map(
              (r) => SimpleDialogOption(
                onPressed: () => Navigator.of(context).pop(r),
                child: Text('$r run${r == 1 ? '' : 's'}'),
              ),
            )
            .toList(),
      ),
    );
    if (newRuns == null || newRuns == delivery.event.runsOffBat) return;

    try {
      await ref.read(liveScoringControllerProvider(matchId).notifier).editDeliveryRuns(
            overNumber: delivery.overNumber,
            ballInOverSeq: delivery.ballInOverSeq,
            rebowlSeq: delivery.rebowlSeq,
            newRuns: newRuns,
            isAdmin: isAdmin,
          );
      if (!context.mounted) return;
      context.showSnack('${delivery.overBallLabel} corrected to $newRuns run(s).');
    } on ScoringRuleViolation catch (e) {
      if (context.mounted) {
        context.showSnack(e.message);
      }
    }
  }

  /// Mid-over correction (wrong bowler picked, injury) — takes effect
  /// from the next delivery, same as [ScoringEngine.setBowler] does when
  /// used normally at an over's start; no ball or wicket is affected.
  Future<void> _handleChangeBowler(BuildContext context, WidgetRef ref) async {
    final state = view.inningsState;
    final candidates = view.bowlingPlayerIds
        .where((id) => id != state.currentBowlerId)
        .map((id) => playersById[id])
        .whereType<Player>()
        .toList();
    if (candidates.isEmpty) {
      context.showSnack('No other bowlers available.');
      return;
    }

    final selected = await showDialog<Player>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Change bowler to'),
        children: candidates
            .map(
              (p) => SimpleDialogOption(
                onPressed: () => Navigator.of(context).pop(p),
                child: Text(p.displayName),
              ),
            )
            .toList(),
      ),
    );
    if (selected == null) return;

    await ref
        .read(liveScoringControllerProvider(matchId).notifier)
        .setBowler(selected.id);
    if (!context.mounted) return;
    context.showSnack('${selected.displayName} is now bowling.');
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
            Row(
              children: [
                Expanded(child: Text('$striker* & $nonStriker  |  Bowler: $bowler')),
                IconButton(
                  icon: const Icon(Icons.swap_horiz),
                  tooltip: 'Retire / substitute batsman',
                  onPressed: () => _handleRetire(context, ref),
                ),
                IconButton(
                  icon: const Icon(Icons.sports_cricket_outlined),
                  tooltip: 'Change bowler',
                  onPressed: () => _handleChangeBowler(context, ref),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (currentOver != null)
              CurrentOverStrip(
                deliveries: currentOver.deliveries,
                onTapBall: (d) => _handleEditBall(context, ref, d),
              ),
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
