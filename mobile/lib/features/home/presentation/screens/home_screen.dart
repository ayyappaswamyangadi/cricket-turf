import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/route_names.dart';
import '../../../notifications/presentation/providers/notification_providers.dart';

/// Dashboard: upcoming match, recent match, live match banner, quick score,
/// pending turf payments, top scorer/bowler, current leaderboard. Built
/// out in M10 — this milestone just wires the notifications bell.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The notifications schema has no read/unread tracking — this badge
    // shows the total inbox count, not an "unread" count.
    final notificationCount = ref.watch(myNotificationsProvider).valueOrNull?.length ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cricket Turf Manager'),
        actions: [
          IconButton(
            icon: Badge(
              isLabelVisible: notificationCount > 0,
              label: Text('$notificationCount'),
              child: const Icon(Icons.notifications_outlined),
            ),
            onPressed: () => context.push(RouteNames.notifications),
          ),
        ],
      ),
      body: const Center(child: Text('Dashboard — coming in later milestones')),
    );
  }
}
