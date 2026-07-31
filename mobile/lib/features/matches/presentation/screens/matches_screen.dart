import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/router/route_names.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/loading_overlay.dart';
import '../../../auth/domain/entities/app_role.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/entities/match.dart';
import '../../domain/entities/match_status.dart';
import '../providers/match_providers.dart';

class MatchesScreen extends ConsumerWidget {
  const MatchesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final matchesAsync = ref.watch(allMatchesProvider);
    final isAdmin = ref.watch(currentRoleProvider) == AppRole.admin;

    return Scaffold(
      appBar: AppBar(title: const Text('Matches')),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: () => context.push(RouteNames.createMatch),
              icon: const Icon(Icons.add),
              label: const Text('New match'),
            )
          : null,
      body: matchesAsync.when(
        loading: () => const LoadingOverlay(),
        error: (e, _) => ErrorState(message: '$e'),
        data: (matches) {
          if (matches.isEmpty) {
            return EmptyState(
              message: isAdmin
                  ? 'No matches yet — create the first one.'
                  : 'No matches yet.',
              icon: Icons.sports_cricket_outlined,
            );
          }
          final live = matches.where((m) => m.isLive).toList();
          final upcoming = matches.where((m) => m.isUpcoming).toList();
          final past = matches
              .where((m) => !m.isLive && !m.isUpcoming)
              .toList();

          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              if (live.isNotEmpty) ..._section(context, 'Live', live),
              if (upcoming.isNotEmpty)
                ..._section(context, 'Upcoming', upcoming),
              if (past.isNotEmpty) ..._section(context, 'Past', past),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _section(BuildContext context, String title, List<Match> matches) {
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Text(title, style: Theme.of(context).textTheme.titleSmall),
      ),
      ...matches.map((m) => _MatchTile(match: m)),
    ];
  }
}

class _MatchTile extends StatelessWidget {
  const _MatchTile({required this.match});

  final Match match;

  Color _statusColor(BuildContext context, MatchStatus status) {
    final scheme = Theme.of(context).colorScheme;
    return switch (status) {
      MatchStatus.live || MatchStatus.inningsBreak => scheme.error,
      MatchStatus.completed => scheme.outline,
      _ => scheme.primary,
    };
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: _statusColor(context, match.status).withValues(alpha: 0.15),
        child: Icon(
          Icons.sports_cricket,
          color: _statusColor(context, match.status),
        ),
      ),
      title: Text(match.name),
      subtitle: Text(
        '${match.venue} • ${DateFormat.yMMMd().format(match.date)} • ${match.overs} overs',
      ),
      trailing: Text(
        match.status.label,
        style: TextStyle(color: _statusColor(context, match.status)),
      ),
      onTap: () => context.push(RouteNames.matchDetailPath(match.id)),
    );
  }
}
