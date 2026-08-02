import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/loading_overlay.dart';
import '../../../auth/domain/entities/app_role.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/entities/turf_venue.dart';
import '../providers/turf_providers.dart';
import '../widgets/add_turf_dialog.dart';

/// Turf venue management (name/address/rate) — needed for match creation
/// to have somewhere to assign a match to. Payment/dues tracking is
/// hidden for now (see the sections that used to live here in git
/// history if that comes back), so this screen is just the venue list.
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
          Text('Turf venues', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          const _TurfList(),
        ],
      ),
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
