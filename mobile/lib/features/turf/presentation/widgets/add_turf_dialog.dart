import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../providers/turf_providers.dart';

Future<void> showAddTurfDialog(BuildContext context, WidgetRef ref) {
  final nameController = TextEditingController();
  final addressController = TextEditingController();
  final rateController = TextEditingController(
    text: '${AppConstants.defaultTurfRatePerHour}',
  );

  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Add turf'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: nameController,
            decoration: const InputDecoration(labelText: 'Name'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: addressController,
            decoration: const InputDecoration(labelText: 'Address (optional)'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: rateController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Rate per hour (₹)'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () async {
            final rate = num.tryParse(rateController.text) ??
                AppConstants.defaultTurfRatePerHour;
            final result = await ref.read(turfRepositoryProvider).createTurf(
                  name: nameController.text.trim(),
                  address: addressController.text.trim().isEmpty
                      ? null
                      : addressController.text.trim(),
                  ratePerHour: rate,
                );
            if (context.mounted) {
              Navigator.of(context).pop();
              result.when(
                ok: (_) {},
                err: (failure) => ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(failure.message))),
              );
            }
          },
          child: const Text('Add'),
        ),
      ],
    ),
  );
}
