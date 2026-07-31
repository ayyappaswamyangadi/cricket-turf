import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/loading_overlay.dart';
import '../../../auth/domain/entities/app_role.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../players/domain/entities/player.dart';
import '../../../players/presentation/providers/player_providers.dart';
import '../../domain/entities/payment.dart';
import '../../domain/entities/turf_venue.dart';
import '../providers/turf_providers.dart';
import '../widgets/add_turf_dialog.dart';

/// Turf dues, payment history, venue management. Admins additionally see
/// the venue list (with rate editing via re-adding — full CRUD-with-edit
/// is a straightforward extension once needed) and every pending payment
/// across the group; players see their own dues/history (also summarized
/// on the profile screen).
class TurfScreen extends ConsumerWidget {
  const TurfScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(currentRoleProvider) == AppRole.admin;

    return Scaffold(
      appBar: AppBar(title: const Text('Turf')),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: () => showAddTurfDialog(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('Add turf'),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (isAdmin) const _OverallExpenseSummary(),
          if (isAdmin) const SizedBox(height: 24),
          Text('Turf venues', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          const _TurfList(),
          const SizedBox(height: 24),
          if (isAdmin) const _PendingPaymentsSection() else const _MyPaymentsSection(),
        ],
      ),
    );
  }
}

class _OverallExpenseSummary extends ConsumerWidget {
  const _OverallExpenseSummary();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totals = ref.watch(turfExpenseTotalsProvider);
    return totals.when(
      loading: () => const SizedBox.shrink(),
      error: (e, _) => const SizedBox.shrink(),
      data: (t) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _Stat('Total collected', '₹${t.$1}'),
              _Stat('Pending overall', '₹${t.$2}'),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value, style: Theme.of(context).textTheme.titleLarge),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _TurfList extends ConsumerWidget {
  const _TurfList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final turfsAsync = ref.watch(turfsProvider);
    return turfsAsync.when(
      loading: () => const LoadingOverlay(),
      error: (e, _) => ErrorState(message: '$e'),
      data: (turfs) {
        if (turfs.isEmpty) {
          return const EmptyState(
            message: 'No turfs added yet.',
            icon: Icons.stadium_outlined,
          );
        }
        return Column(
          children: turfs
              .map(
                (t) => _TurfTile(turf: t),
              )
              .toList(),
        );
      },
    );
  }
}

class _TurfTile extends StatelessWidget {
  const _TurfTile({required this.turf});
  final TurfVenue turf;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.stadium_outlined),
        title: Text(turf.name),
        subtitle: turf.address != null ? Text(turf.address!) : null,
        trailing: Text('₹${turf.ratePerHour}/hr'),
      ),
    );
  }
}

class _PendingPaymentsSection extends ConsumerWidget {
  const _PendingPaymentsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paymentsAsync = ref.watch(allPendingPaymentsProvider);
    final playersAsync = ref.watch(activePlayersProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Pending payments', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        paymentsAsync.when(
          loading: () => const LoadingOverlay(),
          error: (e, _) => ErrorState(message: '$e'),
          data: (payments) {
            if (payments.isEmpty) {
              return const EmptyState(
                message: 'No pending turf payments.',
                icon: Icons.check_circle_outline,
              );
            }
            return playersAsync.when(
              loading: () => const LoadingOverlay(),
              error: (e, _) => ErrorState(message: '$e'),
              data: (players) {
                final byId = {for (final p in players) p.id: p};
                return Column(
                  children: payments
                      .map((p) => _PaymentTile(payment: p, playersById: byId))
                      .toList(),
                );
              },
            );
          },
        ),
      ],
    );
  }
}

class _PaymentTile extends ConsumerWidget {
  const _PaymentTile({required this.payment, required this.playersById});

  final Payment payment;
  final Map<String, Player> playersById;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playerName = playersById[payment.playerId]?.displayName ?? payment.playerId;
    return Card(
      child: ListTile(
        title: Text(playerName),
        subtitle: Text(DateFormat.yMMMd().format(payment.createdAt)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('₹${payment.amount}'),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () async {
                final adminUid = ref.read(authStateProvider).valueOrNull?.uid;
                if (adminUid == null) return;
                await ref
                    .read(turfRepositoryProvider)
                    .markPaid(paymentId: payment.id, markedPaidBy: adminUid);
              },
              child: const Text('Mark paid'),
            ),
          ],
        ),
      ),
    );
  }
}

class _MyPaymentsSection extends ConsumerWidget {
  const _MyPaymentsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paymentsAsync = ref.watch(myPaymentsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('My turf history', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        paymentsAsync.when(
          loading: () => const LoadingOverlay(),
          error: (e, _) => ErrorState(message: '$e'),
          data: (payments) {
            if (payments.isEmpty) {
              return const EmptyState(
                message: 'No turf payments yet.',
                icon: Icons.receipt_long_outlined,
              );
            }
            return Column(
              children: payments
                  .map(
                    (p) => Card(
                      child: ListTile(
                        title: Text('₹${p.amount}'),
                        subtitle: Text(DateFormat.yMMMd().format(p.createdAt)),
                        trailing: Chip(
                          label: Text(p.isPaid ? 'Paid' : 'Pending'),
                          backgroundColor: p.isPaid
                              ? Colors.green.withValues(alpha: 0.15)
                              : Colors.orange.withValues(alpha: 0.15),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            );
          },
        ),
      ],
    );
  }
}
