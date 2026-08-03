import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/router/route_names.dart';
import '../../../../core/widgets/loading_overlay.dart';
import '../../../../core/widgets/snack_bar_extensions.dart';
import '../../../auth/domain/entities/app_role.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../players/domain/entities/player.dart';
import '../../../players/presentation/providers/player_providers.dart';
import '../../../players/presentation/widgets/complete_profile_dialog.dart';
import '../../../teams/presentation/providers/team_providers.dart';
import '../../domain/entities/match.dart';
import '../../domain/entities/match_result.dart';
import '../../domain/entities/match_status.dart';
import '../providers/match_providers.dart';

class MatchDetailScreen extends ConsumerWidget {
  const MatchDetailScreen({required this.matchId, super.key});

  final String matchId;

  Future<void> _deleteMatch(BuildContext context, WidgetRef ref, Match match) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete match?'),
        content: Text(
          'Permanently deletes "${match.name}" and its scoring data. If this match was '
          "completed, everyone's career stats, leaderboards, and turf dues from it are "
          'reversed too. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (!context.mounted) return;

    final result = await ref.read(matchRepositoryProvider).deleteMatch(matchId: match.id);
    if (!context.mounted) return;
    result.when(
      ok: (_) {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(RouteNames.matches);
        }
      },
      err: (failure) => context.showSnack(failure.message),
    );
  }

  Future<void> _startToss(BuildContext context, WidgetRef ref, Match match) async {
    final player = ref.read(currentPlayerProvider).valueOrNull;
    if (player != null && !player.isProfileComplete) {
      final completed = await showCompleteProfileDialog(context, ref, player);
      if (!completed) return;
    }
    if (!context.mounted) return;
    await context.push(RouteNames.tossPath(match.id));
  }

  Future<void> _transferUmpire(
    BuildContext context,
    WidgetRef ref,
    Match match,
    String currentUid,
  ) async {
    final playersAsync = ref.read(activePlayersProvider);
    final players = playersAsync.valueOrNull ?? const [];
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
          matchId: match.id,
          newUmpireId: selected.id,
          transferredBy: currentUid,
        );
    if (!context.mounted) return;
    result.when(
      ok: (_) => context.showSnack('${selected.displayName} is now umpiring this match.'),
      err: (failure) => context.showSnack(failure.message),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final matchAsync = ref.watch(matchProvider(matchId));
    final authUser = ref.watch(authStateProvider).valueOrNull;
    final loadedMatch = matchAsync.valueOrNull;
    final canTransfer =
        loadedMatch != null &&
        authUser != null &&
        !loadedMatch.isCompleted &&
        (authUser.role == AppRole.admin || authUser.uid == loadedMatch.umpireId);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Match'),
        actions: [
          if (canTransfer)
            IconButton(
              icon: const Icon(Icons.swap_horiz),
              tooltip: 'Transfer umpiring',
              onPressed: () =>
                  _transferUmpire(context, ref, loadedMatch, authUser.uid),
            ),
          if (loadedMatch != null && authUser?.role == AppRole.admin)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Delete match',
              onPressed: () => _deleteMatch(context, ref, loadedMatch),
            ),
        ],
      ),
      body: matchAsync.when(
        loading: () => const LoadingOverlay(),
        error: (e, _) => ErrorState(message: '$e'),
        data: (match) {
          if (match == null) {
            return const Center(child: Text('Match not found.'));
          }
          final teamA = ref.watch(teamProvider(match.teamAId));
          final teamB = ref.watch(teamProvider(match.teamBId));
          // Umpiring is scoped per-match (matches.umpireId), not a
          // standing global role — matches firestore.rules'
          // isUmpireForMatch, which checks the same thing.
          final canScore =
              authUser != null &&
              (authUser.role == AppRole.admin || authUser.uid == match.umpireId);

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
              // Umpire is picked later, at the openers step in live
              // scoring — not before the toss — so starting the toss
              // isn't gated on umpireId at all; any signed-in user can
              // start it for a scheduled match (firestore.rules lets
              // anyone signed in record the toss while umpireId is
              // unset).
              if (authUser != null && match.status == MatchStatus.scheduled)
                FilledButton.icon(
                  onPressed: () => _startToss(context, ref, match),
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
                _ResultBanner(
                  result: match.result!,
                  teamAId: match.teamAId,
                  teamAName: teamA.valueOrNull?.name,
                  teamBId: match.teamBId,
                  teamBName: teamB.valueOrNull?.name,
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// `result.margin` from the server is just "won by N wickets/runs" or
/// "Match tied" — it doesn't name the winner, so this looks up the team
/// name from `winnerTeamId` to make the announcement unambiguous.
class _ResultBanner extends StatelessWidget {
  const _ResultBanner({
    required this.result,
    required this.teamAId,
    required this.teamAName,
    required this.teamBId,
    required this.teamBName,
  });

  final MatchResult result;
  final String teamAId;
  final String? teamAName;
  final String teamBId;
  final String? teamBName;

  @override
  Widget build(BuildContext context) {
    final winnerName = result.winnerTeamId == teamAId
        ? teamAName
        : (result.winnerTeamId == teamBId ? teamBName : null);
    final headline = winnerName != null ? '$winnerName ${result.margin}' : result.margin;

    return Card(
      color: Theme.of(context).colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'RESULT',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Theme.of(context).colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              headline,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Theme.of(context).colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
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

