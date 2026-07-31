import 'package:meta/meta.dart';

import '../../../../core/constants/app_constants.dart';

/// Mirrors `turf/{turfId}` — see shared/firestore-schema.md. Named
/// `TurfVenue` (not `Turf`) to avoid clashing with the `turf` feature/
/// package name in imports.
@immutable
class TurfVenue {
  const TurfVenue({
    required this.id,
    required this.name,
    this.address,
    this.ratePerHour = AppConstants.defaultTurfRatePerHour,
  });

  final String id;
  final String name;
  final String? address;
  final num ratePerHour;

  factory TurfVenue.fromMap(String id, Map<String, dynamic> map) {
    return TurfVenue(
      id: id,
      name: map['name'] as String? ?? '',
      address: map['address'] as String?,
      ratePerHour:
          (map['ratePerHour'] as num?) ?? AppConstants.defaultTurfRatePerHour,
    );
  }

  Map<String, dynamic> toMap() => {
    'name': name,
    'address': address,
    'ratePerHour': ratePerHour,
  };
}
