import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/loading_overlay.dart';
import '../../../players/domain/entities/player.dart';
import '../../../players/presentation/providers/player_providers.dart';
import '../../domain/entities/leaderboard_entry.dart';
import '../../domain/entities/statistics_snapshot.dart';
import '../providers/statistics_providers.dart';
import '../widgets/leaderboard_list.dart';

enum _Metric {
  runs('Most Runs', 'runs'),
  wickets('Most Wickets', 'wkts'),
  wins('Most Wins', 'wins'),
  mvp('Most MVP', 'awards'),
  strikeRate('Best Strike Rate', 'SR'),
  economy('Best Economy', 'econ'),
  average('Highest Average', 'avg'),
  sixes('Most Sixes', 'sixes'),
  fours('Most Fours', 'fours'),
  turfPaid('Most Turf Paid', '₹'),
  turfPending('Pending Turf Amount', '₹');

  const _Metric(this.label, this.unit);
  final String label;
  final String unit;

  List<LeaderboardEntry> entriesFrom(StatisticsSnapshot s) => switch (this) {
    _Metric.runs => s.mostRuns,
    _Metric.wickets => s.mostWickets,
    _Metric.wins => s.mostWins,
    _Metric.mvp => s.mostMvp,
    _Metric.strikeRate => s.bestStrikeRate,
    _Metric.economy => s.bestEconomy,
    _Metric.average => s.highestAverage,
    _Metric.sixes => s.mostSixes,
    _Metric.fours => s.mostFours,
    _Metric.turfPaid => s.mostTurfPaid,
    _Metric.turfPending => s.pendingTurfAmount,
  };

  /// Turf/average/SR/economy leaderboards are overall-only — see
  /// LeaderboardPeriodX.supportsAllMetrics.
  bool get overallOnly => this == _Metric.turfPaid || this == _Metric.turfPending;
}

class StatisticsScreen extends ConsumerStatefulWidget {
  const StatisticsScreen({super.key});

  @override
  ConsumerState<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends ConsumerState<StatisticsScreen> {
  LeaderboardPeriod _period = LeaderboardPeriod.overall;
  _Metric _metric = _Metric.runs;

  @override
  Widget build(BuildContext context) {
    final availableMetrics = _period.supportsAllMetrics
        ? _Metric.values
        : _Metric.values.where((m) => !m.overallOnly).toList();
    if (!availableMetrics.contains(_metric)) _metric = availableMetrics.first;

    final statsAsync = ref.watch(statisticsProvider(_period.currentPeriodKey));
    final playersAsync = ref.watch(activePlayersProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Statistics')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: SegmentedButton<LeaderboardPeriod>(
              segments: LeaderboardPeriod.values
                  .map((p) => ButtonSegment(value: p, label: Text(p.label)))
                  .toList(),
              selected: {_period},
              onSelectionChanged: (s) => setState(() => _period = s.first),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: DropdownButtonFormField<_Metric>(
              initialValue: _metric,
              decoration: const InputDecoration(labelText: 'Metric'),
              items: availableMetrics
                  .map((m) => DropdownMenuItem(value: m, child: Text(m.label)))
                  .toList(),
              onChanged: (m) => setState(() => _metric = m ?? _metric),
            ),
          ),
          Expanded(
            child: statsAsync.when(
              loading: () => const LoadingOverlay(),
              error: (e, _) => ErrorState(message: '$e'),
              data: (snapshot) => playersAsync.when(
                loading: () => const LoadingOverlay(),
                error: (e, _) => ErrorState(message: '$e'),
                data: (players) {
                  final byId = {for (final p in players) p.id: p};
                  return ListView(
                    children: [
                      if (_period == LeaderboardPeriod.overall)
                        _CapsRow(snapshot: snapshot, playersById: byId),
                      LeaderboardList(
                        entries: _metric.entriesFrom(snapshot),
                        playersById: byId,
                        valueLabel: _metric.unit,
                        formatValue: (_metric == _Metric.strikeRate ||
                                _metric == _Metric.economy ||
                                _metric == _Metric.average)
                            ? (v) => v.toStringAsFixed(1)
                            : null,
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CapsRow extends StatelessWidget {
  const _CapsRow({required this.snapshot, required this.playersById});

  final StatisticsSnapshot snapshot;
  final Map<String, Player> playersById;

  @override
  Widget build(BuildContext context) {
    final orange = playersById[snapshot.orangeCapPlayerId]?.displayName;
    final purple = playersById[snapshot.purpleCapPlayerId]?.displayName;
    if (orange == null && purple == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          if (orange != null) _CapCard(label: 'Orange Cap', name: orange, color: Colors.orange),
          if (purple != null) _CapCard(label: 'Purple Cap', name: purple, color: Colors.purple),
        ],
      ),
    );
  }
}

class _CapCard extends StatelessWidget {
  const _CapCard({required this.label, required this.name, required this.color});

  final String label;
  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: color.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Icon(Icons.emoji_events, color: color),
            const SizedBox(height: 4),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            Text(name, style: Theme.of(context).textTheme.titleMedium),
          ],
        ),
      ),
    );
  }
}
