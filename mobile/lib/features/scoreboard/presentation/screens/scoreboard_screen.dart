import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/loading_overlay.dart';
import '../../../live_scoring/domain/scoring_engine/models/recorded_delivery.dart';
import '../../../live_scoring/presentation/providers/live_scoring_controller.dart';
import '../../../matches/presentation/providers/match_providers.dart';
import '../../../players/domain/entities/player.dart';
import '../../../players/presentation/providers/player_providers.dart';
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
      data: (summary) {
        if (summary == null) {
          return const Center(child: Text('This innings hasn\'t started yet.'));
        }
        return deliveriesAsync.when(
          loading: () => const LoadingOverlay(),
          error: (e, _) => ErrorState(message: '$e'),
          data: (deliveries) => playersAsync.when(
            loading: () => const LoadingOverlay(),
            error: (e, _) => ErrorState(message: '$e'),
            data: (players) {
              final byId = {for (final p in players) p.id: p};
              return _InningsDetail(summary: summary, deliveries: deliveries, playersById: byId);
            },
          ),
        );
      },
    );
  }
}

class _InningsDetail extends ConsumerWidget {
  const _InningsDetail({
    required this.summary,
    required this.deliveries,
    required this.playersById,
  });

  final InningsSummary summary;
  final List<RecordedDelivery> deliveries;
  final Map<String, Player> playersById;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final battingTeam = ref.watch(teamProvider(summary.battingTeamId));
    final battingEntries = ScorecardCalculator.battingScorecard(deliveries);
    final bowlingEntries = ScorecardCalculator.bowlingFigures(deliveries);
    final fow = ScorecardCalculator.fallOfWickets(deliveries);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        battingTeam.when(
          data: (t) => Text(
            '${t?.name ?? ''} ${summary.runs}/${summary.wickets}',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          loading: () => const SizedBox.shrink(),
          error: (e, _) => const SizedBox.shrink(),
        ),
        Text('${summary.overDisplay} overs • CRR ${summary.currentRunRate.toStringAsFixed(2)} '
            '• Extras ${summary.extrasTotal}'),
        if (summary.target != null)
          Text(
            'Target ${summary.target} • Need ${summary.requiredRuns} off '
            '${summary.ballsRemaining} balls (RRR '
            '${summary.requiredRunRate?.toStringAsFixed(2)})',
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
        BallTimeline(deliveries: deliveries),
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
