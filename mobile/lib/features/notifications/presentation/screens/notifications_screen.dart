import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/router/route_names.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/loading_overlay.dart';
import '../../domain/entities/app_notification.dart';
import '../providers/notification_providers.dart';

const _icons = {
  'match_created': Icons.event_available_outlined,
  'match_starting': Icons.sports_cricket_outlined,
  'live_score_update': Icons.scoreboard_outlined,
  'match_finished': Icons.emoji_events_outlined,
  'turf_payment_pending': Icons.account_balance_wallet_outlined,
  'bet_settlement_pending': Icons.casino_outlined,
};

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    // Deferred to after the first frame — mutating another widget's
    // provider (the home screen's badge) synchronously during this
    // screen's own build/initState would trip Riverpod's
    // modify-during-build guard.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(lastSeenNotificationsAtProvider.notifier).markSeenNow();
    });
  }

  @override
  Widget build(BuildContext context) {
    final notificationsAsync = ref.watch(myNotificationsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: notificationsAsync.when(
        loading: () => const LoadingOverlay(),
        error: (e, _) => ErrorState(message: '$e'),
        data: (notifications) {
          if (notifications.isEmpty) {
            return const EmptyState(
              message: 'No notifications yet.',
              icon: Icons.notifications_none,
            );
          }
          return ListView.builder(
            itemCount: notifications.length,
            itemBuilder: (context, index) => _NotificationTile(
              notification: notifications[index],
            ),
          );
        },
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification});

  final AppNotification notification;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(_icons[notification.type] ?? Icons.notifications_outlined),
      title: Text(notification.title),
      subtitle: Text(notification.body),
      trailing: Text(
        DateFormat.MMMd().add_jm().format(notification.createdAt),
        style: Theme.of(context).textTheme.bodySmall,
      ),
      onTap: notification.matchId == null
          ? null
          : () => context.push(RouteNames.matchDetailPath(notification.matchId!)),
    );
  }
}
