import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/loading_overlay.dart';
import '../../../../core/widgets/snack_bar_extensions.dart';
import '../../../auth/domain/entities/app_role.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../live_scoring/domain/scoring_engine/models/recorded_delivery.dart';
import '../../../live_scoring/domain/scoring_engine/scoring_engine.dart';
import '../../../live_scoring/domain/scoring_engine/scoring_rule_violation.dart';
import '../../../live_scoring/presentation/providers/live_scoring_controller.dart';
import '../../../matches/presentation/providers/match_providers.dart';
import '../../../players/domain/entities/player.dart';
import '../../../players/presentation/providers/player_providers.dart';
import '../../../teams/domain/entities/team.dart';
import '../../../teams/presentation/providers/team_providers.dart';
import '../../domain/entities/innings_summary.dart';
import '../../domain/scorecard_calculator.dart';
import '../providers/scoreboard_providers.dart';
import '../widgets/ball_timeline.dart';
import '../widgets/batting_scorecard_table.dart';
import '../widgets/bowling_figures_table.dart';
import '../widgets/fall_of_wickets_list.dart';
import '../widgets/worm_graph.dart';

/// Full scoreboard: live/final score header, worm graph comparing both
/// innings, batting/bowling scorecards, fall of wickets, and the
/// ball-by-ball timeline. Reads the Cloud-Functions-maintained `innings`
/// docs for the headline numbers (authoritative for every viewer) and the
/// `balls` log for everything derived (scorecards/timeline/graph).
class ScoreboardScreen extends ConsumerWidget {
  const ScoreboardScreen({required this.matchId, super.key});

  final String matchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final matchAsync = ref.watch(matchProvider(matchId));

    return Scaffold(
      appBar: AppBar(title: const Text('Scoreboard')),
      body: matchAsync.when(
        loading: () => const LoadingOverlay(),
        error: (e, _) => ErrorState(message: '$e'),
        data: (match) {
          if (match == null) return const Center(child: Text('Match not found.'));
          final datasource = ref.read(liveScoringDatasourceProvider);
          final innings1Id = datasource.inningsId(matchId, 1);
          final innings2Id = datasource.inningsId(matchId, 2);
          final hasSecondInnings = (match.currentInningsNo ?? 1) >= 2;

          return DefaultTabController(
            length: hasSecondInnings ? 3 : 2,
            child: Column(
              children: [
                TabBar(
                  tabs: [
                    const Tab(text: 'Innings 1'),
                    if (hasSecondInnings) const Tab(text: 'Innings 2'),
                    const Tab(text: 'Worm graph'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _InningsView(matchId: matchId, inningsId: innings1Id),
                      if (hasSecondInnings)
                        _InningsView(matchId: matchId, inningsId: innings2Id),
                      _WormGraphView(
                        matchId: matchId,
                        innings1Id: innings1Id,
                        innings2Id: hasSecondInnings ? innings2Id : null,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _InningsView extends ConsumerWidget {
  const _InningsView({required this.matchId, required this.inningsId});

  final String matchId;
  final String inningsId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(inningsSummaryProvider(inningsId));
    final deliveriesAsync = ref.watch(inningsDeliveriesProvider(inningsId));
    final playersAsync = ref.watch(activePlayersProvider);

    return summaryAsync.when(
      loading: () => const LoadingOverlay(),
      error: (e, _) => ErrorState(message: '$e'),
      data: (summary) => deliveriesAsync.when(
        loading: () => const LoadingOverlay(),
        error: (e, _) => ErrorState(message: '$e'),
        data: (deliveries) {
          // `summary` (the innings/{id} doc) can be missing for matches
          // played before it was reliably created for every innings —
          // don't let that block the whole screen (including admin's
          // ability to fix a ball) when the underlying `balls` data is
          // actually there; _InningsDetail derives everything it needs
          // from `deliveries` in that case instead.
          if (summary == null && deliveries.isEmpty) {
            return const Center(child: Text('This innings hasn\'t started yet.'));
          }
          return playersAsync.when(
            loading: () => const LoadingOverlay(),
            error: (e, _) => ErrorState(message: '$e'),
            data: (players) {
              final byId = {for (final p in players) p.id: p};
              return _InningsDetail(
                matchId: matchId,
                inningsId: inningsId,
                summary: summary,
                deliveries: deliveries,
                playersById: byId,
              );
            },
          );
        },
      ),
    );
  }
}

class _InningsDetail extends ConsumerWidget {
  const _InningsDetail({
    required this.matchId,
    required this.inningsId,
    required this.summary,
    required this.deliveries,
    required this.playersById,
  });

  final String matchId;
  final String inningsId;
  // Null for matches played before every innings reliably got its own
  // innings/{id} doc — build() below falls back to deriving everything
  // it needs straight from `deliveries` instead, rather than blocking
  // the whole screen (including admin's ability to fix a ball) on it.
  final InningsSummary? summary;
  final List<RecordedDelivery> deliveries;
  final Map<String, Player> playersById;

  /// Parses the innings number from the doc id convention
  /// `${matchId}_${inningsNo}` — only needed as a fallback when
  /// [summary] (which normally carries this) is missing.
  int get _inningsNoFromId => int.tryParse(inningsId.split('_').last) ?? 1;

  /// Admin-only, any over, even after the match has completed — see
  /// editHistoricalDeliveryRuns's doc for what this doesn't retroactively
  /// fix (stats/turf/bets already settled from the pre-correction score).
  Future<void> _handleEditBall(
    BuildContext context,
    WidgetRef ref,
    RecordedDelivery delivery,
    int totalOvers,
    int maxWickets,
    int? target,
  ) async {
    final recordedBy = ref.read(authStateProvider).valueOrNull?.uid;
    if (recordedBy == null) return;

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
      await editHistoricalDeliveryRuns(
        ref: ref,
        matchId: matchId,
        inningsId: inningsId,
        inningsNo: summary?.inningsNo ?? _inningsNoFromId,
        totalOvers: totalOvers,
        maxWickets: maxWickets,
        target: target,
        deliveries: deliveries,
        overNumber: delivery.overNumber,
        ballInOverSeq: delivery.ballInOverSeq,
        rebowlSeq: delivery.rebowlSeq,
        newRuns: newRuns,
        recordedBy: recordedBy,
      );
      if (!context.mounted) return;
      context.showSnack('${delivery.overBallLabel} corrected to $newRuns run(s).');
    } on ScoringRuleViolation catch (e) {
      if (context.mounted) {
        context.showSnack(e.message);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final matchAsync = ref.watch(matchProvider(matchId));
    final match = matchAsync.valueOrNull;
    final isAdmin = ref.watch(currentRoleProvider) == AppRole.admin;

    final battingTeamId = summary?.battingTeamId ??
        (match == null
            ? null
            : (_inningsNoFromId == 1
                ? match.battingFirstTeamId
                : (match.battingFirstTeamId == match.teamAId
                    ? match.teamBId
                    : match.teamAId)));
    final battingTeam = battingTeamId == null
        ? const AsyncValue<Team?>.data(null)
        : ref.watch(teamProvider(battingTeamId));

    final battingEntries = ScorecardCalculator.battingScorecard(deliveries);
    final bowlingEntries = ScorecardCalculator.bowlingFigures(deliveries);
    final fow = ScorecardCalculator.fallOfWickets(deliveries);

    final squadSize = battingTeam.valueOrNull?.playerIds.length ?? 11;
    final maxWickets = squadSize > 1 ? squadSize - 1 : 1;

    // Same math as the summary doc would have — just replayed from the
    // raw balls client-side when that doc doesn't exist.
    final fallbackState = summary == null
        ? ScoringEngine.replay(
            inningsNo: _inningsNoFromId,
            totalOvers: match?.overs ?? 20,
            deliveries: deliveries,
            maxWickets: maxWickets,
          ).state
        : null;

    final runs = summary?.runs ?? fallbackState!.runs;
    final wickets = summary?.wickets ?? fallbackState!.wickets;
    final overDisplay = summary?.overDisplay ?? fallbackState!.overDisplay;
    final currentRunRate = summary?.currentRunRate ?? fallbackState!.currentRunRate;
    final extrasTotal = summary?.extrasTotal ??
        (fallbackState!.extras.wides +
            fallbackState.extras.noBalls +
            fallbackState.extras.byes +
            fallbackState.extras.legByes);
    final target = summary?.target;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        battingTeam.when(
          data: (t) => Text(
            '${t?.name ?? ''} $runs/$wickets',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          loading: () => const SizedBox.shrink(),
          error: (e, _) => const SizedBox.shrink(),
        ),
        Text(
          '$overDisplay overs • CRR ${currentRunRate.toStringAsFixed(2)} '
          '• Extras $extrasTotal',
        ),
        if (target != null)
          Text(
            'Target $target • Need ${summary!.requiredRuns} off '
            '${summary!.ballsRemaining} balls (RRR '
            '${summary!.requiredRunRate?.toStringAsFixed(2)})',
          ),
        const SizedBox(height: 16),
        Text('Batting', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        BattingScorecardTable(entries: battingEntries, playersById: playersById),
        const SizedBox(height: 24),
        Text('Bowling', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        BowlingFiguresTable(entries: bowlingEntries, playersById: playersById),
        const SizedBox(height: 24),
        Text('Fall of wickets', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        FallOfWicketsList(fallOfWickets: fow, playersById: playersById),
        const SizedBox(height: 24),
        Text('Ball by ball', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        BallTimeline(
          deliveries: deliveries,
          playersById: playersById,
          onTapBall: !isAdmin || match == null
              ? null
              : (d) => _handleEditBall(context, ref, d, match.overs, maxWickets, target),
        ),
      ],
    );
  }
}

class _WormGraphView extends ConsumerWidget {
  const _WormGraphView({
    required this.matchId,
    required this.innings1Id,
    this.innings2Id,
  });

  final String matchId;
  final String innings1Id;
  final String? innings2Id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final innings1Deliveries = ref.watch(inningsDeliveriesProvider(innings1Id));
    final AsyncValue<List<RecordedDelivery>> innings2Deliveries = innings2Id == null
        ? const AsyncValue.data(<RecordedDelivery>[])
        : ref.watch(inningsDeliveriesProvider(innings2Id!));

    return innings1Deliveries.when(
      loading: () => const LoadingOverlay(),
      error: (e, _) => ErrorState(message: '$e'),
      data: (d1) => innings2Deliveries.when(
        loading: () => const LoadingOverlay(),
        error: (e, _) => ErrorState(message: '$e'),
        data: (d2) => Padding(
          padding: const EdgeInsets.all(16),
          child: WormGraph(
            innings1Points: ScorecardCalculator.wormGraphPoints(d1),
            innings1Label: 'Innings 1',
            innings2Points: innings2Id == null
                ? null
                : ScorecardCalculator.wormGraphPoints(d2),
            innings2Label: innings2Id == null ? null : 'Innings 2',
          ),
        ),
      ),
    );
  }
}
