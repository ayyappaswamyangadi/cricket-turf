import 'package:meta/meta.dart';

import 'over_state.dart';
import 'recorded_delivery.dart';

/// What [ScoringEngine.applyDelivery] hands back after committing one
/// delivery — the UI reacts to [overCompleted]/[inningsCompleted] to show
/// the "end of over" banner or the innings/match result screen.
@immutable
class ScoringResult {
  const ScoringResult({
    required this.delivery,
    this.overCompleted,
    this.inningsCompleted = false,
  });

  final RecordedDelivery delivery;
  final OverSummary? overCompleted;
  final bool inningsCompleted;
}
