import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/route_names.dart';
import '../../../../core/widgets/loading_overlay.dart';
import '../../../../core/widgets/snack_bar_extensions.dart';
import '../../../matches/presentation/providers/match_providers.dart';
import '../../../players/domain/entities/player.dart';
import '../../../players/presentation/providers/player_providers.dart';
import '../../../players/presentation/widgets/complete_profile_dialog.dart';
import '../../../teams/presentation/providers/team_providers.dart';

/// Umpire taps through: toss winner -> bat or bowl. No typing. Recording
/// the toss (MatchRepository.recordToss) flips the match to `live` and
/// sets `battingFirstTeamId`/`currentInningsNo` — the live scoring screen
/// then prompts for openers on first entry.
///
/// The winner can either be flipped in-app (fair 50/50 pick, so both
/// captains can watch the same screen decide it) or picked manually for
/// teams that still toss a physical coin.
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
  bool _flipping = false;
  bool _profileCheckStarted = false;

  // Defense-in-depth: a player who reaches this screen directly
  // (bypassing MatchDetailScreen's "Start toss" gate) must still
  // complete their profile before the match can be started.
  Future<void> _ensureProfileComplete(Player player) async {
    if (_profileCheckStarted) return;
    _profileCheckStarted = true;
    final completed = await showCompleteProfileDialog(context, ref, player);
    if (!mounted) return;
    if (!completed) {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(RouteNames.matchDetailPath(widget.matchId));
      }
    }
  }

  Future<void> _flipCoin(String teamAId, String teamBId) async {
    if (_flipping) return;
    final result = Random().nextBool() ? teamAId : teamBId;
    setState(() {
      _flipping = true;
      _decision = null;
    });
    for (var i = 0; i < 8; i++) {
      await Future.delayed(const Duration(milliseconds: 90));
      if (!mounted) return;
      setState(() => _winnerTeamId = i.isEven ? teamAId : teamBId);
    }
    if (!mounted) return;
    setState(() {
      _winnerTeamId = result;
      _flipping = false;
    });
  }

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
      // pushReplacement (not go) — go replaces the whole nav stack, which
      // would leave live scoring with no way back to match detail; this
      // swaps only this screen, so match detail (which pushed the toss
      // screen) stays underneath as the back target.
      ok: (_) => context.pushReplacement(RouteNames.liveScoringPath(widget.matchId)),
      err: (failure) => context.showSnack(failure.message),
    );
  }

  @override
  Widget build(BuildContext context) {
    final matchAsync = ref.watch(matchProvider(widget.matchId));
    final currentPlayer = ref.watch(currentPlayerProvider).valueOrNull;

    if (currentPlayer != null && !currentPlayer.isProfileComplete && !_profileCheckStarted) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _ensureProfileComplete(currentPlayer));
    }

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
                      FilledButton.tonalIcon(
                        onPressed: _flipping ? null : () => _flipCoin(a.id, b.id),
                        icon: _flipping
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.monetization_on_outlined),
                        label: Text(_flipping ? 'Flipping…' : 'Flip coin'),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'No physical coin needed — flip decides the winner fairly, right here.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Who won the toss?',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 16),
                      IgnorePointer(
                        ignoring: _flipping,
                        child: SegmentedButton<String>(
                          segments: [
                            ButtonSegment(value: a.id, label: Text(a.name)),
                            ButtonSegment(value: b.id, label: Text(b.name)),
                          ],
                          selected: _winnerTeamId == null ? {} : {_winnerTeamId!},
                          emptySelectionAllowed: true,
                          onSelectionChanged: (s) =>
                              setState(() => _winnerTeamId = s.isEmpty ? null : s.first),
                        ),
                      ),
                      const SizedBox(height: 32),
                      Text(
                        'Elected to?',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 16),
                      IgnorePointer(
                        ignoring: _flipping,
                        child: SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(value: 'bat', label: Text('Bat')),
                            ButtonSegment(value: 'bowl', label: Text('Bowl')),
                          ],
                          selected: _decision == null ? {} : {_decision!},
                          emptySelectionAllowed: true,
                          onSelectionChanged: (s) =>
                              setState(() => _decision = s.isEmpty ? null : s.first),
                        ),
                      ),
                      const Spacer(),
                      FilledButton(
                        onPressed:
                            (_winnerTeamId != null &&
                                    _decision != null &&
                                    !_submitting &&
                                    !_flipping)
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
