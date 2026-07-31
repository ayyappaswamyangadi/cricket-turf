import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/route_names.dart';
import '../../../../core/widgets/loading_overlay.dart';
import '../../../matches/presentation/providers/match_providers.dart';
import '../../../teams/presentation/providers/team_providers.dart';

/// Umpire taps through: toss winner -> bat or bowl. No typing. Recording
/// the toss (MatchRepository.recordToss) flips the match to `live` and
/// sets `battingFirstTeamId`/`currentInningsNo` — the live scoring screen
/// then prompts for openers on first entry.
class TossScreen extends ConsumerStatefulWidget {
  const TossScreen({required this.matchId, super.key});

  final String matchId;

  @override
  ConsumerState<TossScreen> createState() => _TossScreenState();
}

class _TossScreenState extends ConsumerState<TossScreen> {
  String? _winnerTeamId;
  String? _decision; // "bat" | "bowl"
  bool _submitting = false;

  Future<void> _submit(String teamAId, String teamBId) async {
    if (_winnerTeamId == null || _decision == null) return;
    setState(() => _submitting = true);

    final battingFirstTeamId = _decision == 'bat'
        ? _winnerTeamId!
        : (_winnerTeamId == teamAId ? teamBId : teamAId);

    final result = await ref
        .read(matchRepositoryProvider)
        .recordToss(
          matchId: widget.matchId,
          winnerTeamId: _winnerTeamId!,
          decision: _decision!,
          battingFirstTeamId: battingFirstTeamId,
        );

    if (!mounted) return;
    setState(() => _submitting = false);
    result.when(
      ok: (_) => context.go(RouteNames.liveScoringPath(widget.matchId)),
      err: (failure) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(failure.message))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final matchAsync = ref.watch(matchProvider(widget.matchId));

    return Scaffold(
      appBar: AppBar(title: const Text('Toss')),
      body: matchAsync.when(
        loading: () => const LoadingOverlay(),
        error: (e, _) => ErrorState(message: '$e'),
        data: (match) {
          if (match == null) return const Center(child: Text('Match not found.'));
          final teamA = ref.watch(teamProvider(match.teamAId));
          final teamB = ref.watch(teamProvider(match.teamBId));

          return teamA.when(
            loading: () => const LoadingOverlay(),
            error: (e, _) => ErrorState(message: '$e'),
            data: (a) => teamB.when(
              loading: () => const LoadingOverlay(),
              error: (e, _) => ErrorState(message: '$e'),
              data: (b) {
                if (a == null || b == null) {
                  return const Center(child: Text('Teams not found.'));
                }
                return Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Who won the toss?',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 16),
                      SegmentedButton<String>(
                        segments: [
                          ButtonSegment(value: a.id, label: Text(a.name)),
                          ButtonSegment(value: b.id, label: Text(b.name)),
                        ],
                        selected: _winnerTeamId == null ? {} : {_winnerTeamId!},
                        emptySelectionAllowed: true,
                        onSelectionChanged: (s) =>
                            setState(() => _winnerTeamId = s.isEmpty ? null : s.first),
                      ),
                      const SizedBox(height: 32),
                      Text(
                        'Elected to?',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 16),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'bat', label: Text('Bat')),
                          ButtonSegment(value: 'bowl', label: Text('Bowl')),
                        ],
                        selected: _decision == null ? {} : {_decision!},
                        emptySelectionAllowed: true,
                        onSelectionChanged: (s) =>
                            setState(() => _decision = s.isEmpty ? null : s.first),
                      ),
                      const Spacer(),
                      FilledButton(
                        onPressed:
                            (_winnerTeamId != null && _decision != null && !_submitting)
                                ? () => _submit(a.id, b.id)
                                : null,
                        child: _submitting
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Start match'),
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
