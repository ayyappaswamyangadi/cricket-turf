import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/firestore_paths.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/entities/statistics_snapshot.dart';
import '../../domain/period_key.dart';

/// Reads `statistics/{periodKey}` directly — entirely
/// Cloud-Functions-maintained, no client-side aggregation. Missing doc
/// (e.g. no matches played yet this week) maps to
/// [StatisticsSnapshot.empty] rather than null, so the UI doesn't need a
/// separate "no data" branch on top of empty-list handling.
final statisticsProvider = StreamProvider.family<StatisticsSnapshot, String>((
  ref,
  periodKey,
) {
  if (!ref.watch(isSignedInProvider)) {
    return Stream.value(StatisticsSnapshot.empty);
  }
  return FirebaseFirestore.instance
      .collection(FirestorePaths.statistics)
      .doc(periodKey)
      .snapshots()
      .map(
        (snap) => snap.exists
            ? StatisticsSnapshot.fromMap(snap.data()!)
            : StatisticsSnapshot.empty,
      );
});

enum LeaderboardPeriod { weekly, monthly, yearly, overall }

extension LeaderboardPeriodX on LeaderboardPeriod {
  String get label => switch (this) {
    LeaderboardPeriod.weekly => 'Weekly',
    LeaderboardPeriod.monthly => 'Monthly',
    LeaderboardPeriod.yearly => 'Yearly',
    LeaderboardPeriod.overall => 'Overall',
  };

  String get currentPeriodKey => switch (this) {
    LeaderboardPeriod.weekly => PeriodKey.currentWeekly(),
    LeaderboardPeriod.monthly => PeriodKey.currentMonthly(),
    LeaderboardPeriod.yearly => PeriodKey.currentYearly(),
    LeaderboardPeriod.overall => PeriodKey.overall,
  };

  /// Turf/cap/match-record leaderboards only exist on the overall doc —
  /// see firebase/functions/src/lib/statistics.ts's doc comment.
  bool get supportsAllMetrics => this == LeaderboardPeriod.overall;
}
