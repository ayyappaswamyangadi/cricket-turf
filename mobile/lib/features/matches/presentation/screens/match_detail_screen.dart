import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/router/route_names.dart';
import '../../../../core/widgets/loading_overlay.dart';
import '../../../auth/domain/entities/app_role.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../teams/presentation/providers/team_providers.dart';
import '../../domain/entities/match_status.dart';
import '../providers/match_providers.dart';

class MatchDetailScreen extends ConsumerWidget {
  const MatchDetailScreen({required this.matchId, super.key});

  final String matchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final matchAsync = ref.watch(matchProvider(matchId));
    final authUser = ref.watch(authStateProvider).valueOrNull;

    return Scaffold(
      appBar: AppBar(title: const Text('Match')),
      body: matchAsync.when(
        loading: () => const LoadingOverlay(),
        error: (e, _) => ErrorState(message: '$e'),
        data: (match) {
          if (match == null) {
            return const Center(child: Text('Match not found.'));
          }
          final teamA = ref.watch(teamProvider(match.teamAId));
          final teamB = ref.watch(teamProvider(match.teamBId));
          final canScore =
              authUser != null &&
              (authUser.role == AppRole.admin ||
                  (authUser.role == AppRole.umpire &&
                      authUser.uid == match.umpireId));

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(match.name, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text(
                '${match.venue} • ${DateFormat.yMMMd().format(match.date)} • ${match.overs} overs',
              ),
              const SizedBox(height: 8),
              Chip(label: Text(match.status.label)),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: teamA.when(
                      data: (t) => _TeamCard(name: t?.name ?? 'Team A', count: t?.playerIds.length ?? 0),
                      loading: () => const _TeamCard(name: '…', count: 0),
                      error: (e, _) => const _TeamCard(name: 'Error', count: 0),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: teamB.when(
                      data: (t) => _TeamCard(name: t?.name ?? 'Team B', count: t?.playerIds.length ?? 0),
                      loading: () => const _TeamCard(name: '…', count: 0),
                      error: (e, _) => const _TeamCard(name: 'Error', count: 0),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              if (canScore && match.status == MatchStatus.scheduled)
                FilledButton.icon(
                  onPressed: () => context.push(RouteNames.tossPath(match.id)),
                  icon: const Icon(Icons.sports_cricket),
                  label: const Text('Start toss'),
                ),
              if (canScore && match.isLive)
                FilledButton.icon(
                  onPressed: () =>
                      context.push(RouteNames.liveScoringPath(match.id)),
                  icon: const Icon(Icons.play_circle_outline),
                  label: const Text('Continue scoring'),
                ),
              if (match.isLive || match.isCompleted)
                OutlinedButton.icon(
                  onPressed: () =>
                      context.push(RouteNames.scoreboardPath(match.id)),
                  icon: const Icon(Icons.scoreboard_outlined),
                  label: const Text('View scoreboard'),
                ),
              if (match.isCompleted && match.result != null) ...[
                const SizedBox(height: 16),
                Text(
                  match.result!.margin,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _TeamCard extends StatelessWidget {
  const _TeamCard({required this.name, required this.count});

  final String name;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(name, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text('$count players'),
          ],
        ),
      ),
    );
  }
}
