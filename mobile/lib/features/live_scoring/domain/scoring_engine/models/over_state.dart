import 'package:meta/meta.dart';

import 'recorded_delivery.dart';

/// All deliveries (including rebowls) bowled so far in one over.
@immutable
class OverState {
  const OverState({required this.overNumber, required this.deliveries});

  final int overNumber;
  final List<RecordedDelivery> deliveries;

  int get legalBallCount => deliveries.where((d) => d.isLegalDelivery).length;

  bool get isComplete => legalBallCount >= 6;

  int get runsThisOver => deliveries.fold(0, (sum, d) => sum + d.totalRuns);

  int get wicketsThisOver =>
      deliveries.where((d) => d.dismissal != null).length;

  String? get bowlerId =>
      deliveries.isNotEmpty ? deliveries.first.bowlerId : null;
}

/// One completed over's summary, surfaced to the UI right when the 6th
/// legal ball lands so it can show the "end of over" banner and prompt the
/// umpire for a new bowler.
@immutable
class OverSummary {
  const OverSummary({
    required this.overNumber,
    required this.runs,
    required this.wickets,
    required this.bowlerId,
  });

  final int overNumber;
  final int runs;
  final int wickets;
  final String bowlerId;
}
