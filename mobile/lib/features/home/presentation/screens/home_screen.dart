import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/router/route_names.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/loading_overlay.dart';
import '../../../auth/domain/entities/app_role.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../matches/domain/entities/match.dart';
import '../../../matches/presentation/providers/match_providers.dart';
import '../../../notifications/presentation/providers/notification_providers.dart';
import '../../../players/presentation/providers/player_providers.dart';
import '../../../statistics/presentation/providers/statistics_providers.dart';

/// Home dashboard: live match banner, upcoming/recent match, pending turf
/// payments, top scorer/bowler, and a snapshot of the overall leaderboard
/// — the spec's home-screen requirement list, each backed by a provider
/// already built in an earlier milestone (matches: M4, turf: M7,
/// statistics: this milestone).
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notificationCount = ref.watch(myNotificationsProvider).valueOrNull?.length ?? 0;
    final matchesAsync = ref.watch(allMatchesProvider);
    final isAdmin = ref.watch(currentRoleProvider) == AppRole.admin;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cricket Turf Manager'),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            icon: Badge(
              isLabelVisible: notificationCount > 0,
              label: Text('$notificationCount'),
              child: const Icon(Icons.notifications_outlined),
            ),
            onPressed: () => context.push(RouteNames.notifications),
          ),
        ],
      ),
      body: matchesAsync.when(
        loading: () => const LoadingOverlay(),
        error: (e, _) => ErrorState(message: '$e'),
        data: (matches) {
          final live = matches.where((m) => m.isLive).toList();
          final upcoming = matches.where((m) => m.isUpcoming).toList();
          final recent = matches.where((m) => m.isCompleted).toList();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (live.isNotEmpty) _LiveMatchBanner(match: live.first),
              if (live.isNotEmpty) const SizedBox(height: 16),
              const _SectionTitle('Upcoming match'),
              upcoming.isEmpty
                  ? const EmptyState(message: 'No upcoming matches.')
                  : _MatchCard(match: upcoming.first),
              const SizedBox(height: 16),
              const _SectionTitle('Recent match'),
              recent.isEmpty
                  ? const EmptyState(message: 'No completed matches yet.')
                  : _MatchCard(match: recent.first),
              const SizedBox(height: 16),
              const _PendingTurfCard(),
              const SizedBox(height: 16),
              const _TopPerformersCard(),
              const SizedBox(height: 16),
              const _LeaderboardPreviewCard(),
              if (isAdmin) ...[
                const SizedBox(height: 16),
                const _SectionTitle('Admin'),
                ListTile(
                  leading: const Icon(Icons.add_circle_outline),
                  title: const Text('Create match'),
                  onTap: () => context.push(RouteNames.createMatch),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}

class _LiveMatchBanner extends StatelessWidget {
  const _LiveMatchBanner({required this.match});
  final Match match;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.errorContainer,
      child: ListTile(
        leading: Icon(Icons.circle, color: scheme.error, size: 12),
        title: Text('${match.name} — LIVE'),
        subtitle: Text(match.venue),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push(RouteNames.scoreboardPath(match.id)),
      ),
    );
  }
}

class _MatchCard extends StatelessWidget {
  const _MatchCard({required this.match});
  final Match match;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        title: Text(match.name),
        subtitle: Text(
          '${match.venue} • ${DateFormat.yMMMd().format(match.date)}',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push(RouteNames.matchDetailPath(match.id)),
      ),
    );
  }
}

class _PendingTurfCard extends ConsumerWidget {
  const _PendingTurfCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playerAsync = ref.watch(currentPlayerProvider);
    return playerAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (e, _) => const SizedBox.shrink(),
      data: (player) {
        final pending = player?.turf.pendingAmount ?? 0;
        if (pending <= 0) return const SizedBox.shrink();
        return Card(
          child: ListTile(
            leading: const Icon(Icons.account_balance_wallet_outlined),
            title: Text('₹$pending turf due'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(RouteNames.turf),
          ),
        );
      },
    );
  }
}

class _TopPerformersCard extends ConsumerWidget {
  const _TopPerformersCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(statisticsProvider(LeaderboardPeriod.overall.currentPeriodKey));
    final playersAsync = ref.watch(activePlayersProvider);

    return statsAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (e, _) => const SizedBox.shrink(),
      data: (stats) => playersAsync.when(
        loading: () => const SizedBox.shrink(),
        error: (e, _) => const SizedBox.shrink(),
        data: (players) {
          final byId = {for (final p in players) p.id: p};
          final topScorer = stats.mostRuns.isEmpty ? null : stats.mostRuns.first;
          final topBowler = stats.mostWickets.isEmpty ? null : stats.mostWickets.first;
          if (topScorer == null && topBowler == null) return const SizedBox.shrink();
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  if (topScorer != null)
                    _PerformerTile(
                      label: 'Top scorer',
                      name: byId[topScorer.playerId]?.displayName ?? topScorer.playerId,
                      value: '${topScorer.value} runs',
                    ),
                  if (topBowler != null)
                    _PerformerTile(
                      label: 'Top bowler',
                      name: byId[topBowler.playerId]?.displayName ?? topBowler.playerId,
                      value: '${topBowler.value} wkts',
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PerformerTile extends StatelessWidget {
  const _PerformerTile({required this.label, required this.name, required this.value});
  final String label;
  final String name;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        Text(name, style: Theme.of(context).textTheme.titleMedium),
        Text(value),
      ],
    );
  }
}

class _LeaderboardPreviewCard extends ConsumerWidget {
  const _LeaderboardPreviewCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(statisticsProvider(LeaderboardPeriod.overall.currentPeriodKey));
    final playersAsync = ref.watch(activePlayersProvider);

    return statsAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (e, _) => const SizedBox.shrink(),
      data: (stats) => playersAsync.when(
        loading: () => const SizedBox.shrink(),
        error: (e, _) => const SizedBox.shrink(),
        data: (players) {
          final byId = {for (final p in players) p.id: p};
          final top3 = stats.mostRuns.take(3).toList();
          if (top3.isEmpty) return const SizedBox.shrink();
          return Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Leaderboard — Most Runs', style: Theme.of(context).textTheme.titleMedium),
                      TextButton(
                        onPressed: () => context.push(RouteNames.statistics),
                        child: const Text('See all'),
                      ),
                    ],
                  ),
                ),
                ...top3.asMap().entries.map(
                  (e) => ListTile(
                    leading: CircleAvatar(child: Text('${e.key + 1}')),
                    title: Text(byId[e.value.playerId]?.displayName ?? e.value.playerId),
                    trailing: Text('${e.value.value} runs'),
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
