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

class MatchesScreen extends ConsumerStatefulWidget {
  const MatchesScreen({super.key});

  @override
  ConsumerState<MatchesScreen> createState() => _MatchesScreenState();
}

class _MatchesScreenState extends ConsumerState<MatchesScreen> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Match> _filtered(List<Match> matches) {
    if (_query.isEmpty) return matches;
    final q = _query.toLowerCase();
    return matches
        .where(
          (m) => m.name.toLowerCase().contains(q) || m.venue.toLowerCase().contains(q),
        )
        .toList();
  }

  bool _includesViewer(Match m, String uid) =>
      m.playerIds.contains(uid) || m.umpireId == uid;

  @override
  Widget build(BuildContext context) {
    final matchesAsync = ref.watch(allMatchesProvider);
    final authUser = ref.watch(authStateProvider).valueOrNull;
    final isAdmin = authUser?.role == AppRole.admin;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Matches'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search by match name or venue',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(RouteNames.createMatch),
        icon: const Icon(Icons.add),
        label: const Text('New match'),
      ),
      body: matchesAsync.when(
        loading: () => const LoadingOverlay(),
        error: (e, _) => ErrorState(message: '$e'),
        data: (allMatches) {
          // Non-admins only ever see matches they're actually part of
          // (as a player or the assigned umpire); admins see everything.
          final visibleMatches = isAdmin || authUser == null
              ? allMatches
              : allMatches
                  .where((m) => _includesViewer(m, authUser.uid))
                  .toList();
          final matches = _filtered(visibleMatches);
          if (matches.isEmpty) {
            return EmptyState(
              message: _query.isNotEmpty
                  ? 'No matches found for "$_query".'
                  : 'No matches yet — create the first one.',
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
              if (live.isNotEmpty)
                ..._section(context, 'Live', live, isAdmin, authUser?.uid),
              if (upcoming.isNotEmpty)
                ..._section(
                  context,
                  'Upcoming',
                  upcoming,
                  isAdmin,
                  authUser?.uid,
                ),
              if (past.isNotEmpty)
                ..._section(context, 'Past', past, isAdmin, authUser?.uid),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _section(
    BuildContext context,
    String title,
    List<Match> matches,
    bool isAdmin,
    String? viewerUid,
  ) {
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Text(title, style: Theme.of(context).textTheme.titleSmall),
      ),
      ...matches.map(
        (m) => _MatchTile(
          match: m,
          viewerIncluded: isAdmin && viewerUid != null
              ? _includesViewer(m, viewerUid)
              : null,
        ),
      ),
    ];
  }
}

class _MatchTile extends StatelessWidget {
  const _MatchTile({required this.match, this.viewerIncluded});

  final Match match;

  /// Whether the signed-in admin is themselves a player/umpire in this
  /// match — null when the viewer isn't an admin, since non-admins only
  /// ever see matches they're already part of.
  final bool? viewerIncluded;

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
      trailing: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            match.status.label,
            style: TextStyle(color: _statusColor(context, match.status)),
          ),
          if (viewerIncluded != null)
            Text(
              viewerIncluded! ? "You're in" : 'Not in this match',
              style: Theme.of(context).textTheme.bodySmall,
            ),
        ],
      ),
      onTap: () => context.push(RouteNames.matchDetailPath(match.id)),
    );
  }
}
