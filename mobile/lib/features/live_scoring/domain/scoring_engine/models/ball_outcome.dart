/// What happened on a delivery. Mirrors the tap-only outcome buttons in the
/// live-scoring UI — the umpire never types, only picks one of these.
enum BallOutcome { dot, runs, wide, noBall, bye, legBye, wicket }

/// Whether an [outcome] counts toward the over's 6 legal balls.
///
/// Both [BallOutcome.wide] and [BallOutcome.noBall] are illegal deliveries
/// — this single predicate is what makes the ball slot NOT advance for
/// either of them. See [BallOutcome.noBall]'s doc for how the two still
/// differ in run-scoring.
extension BallOutcomeX on BallOutcome {
  bool get isLegalDelivery =>
      this != BallOutcome.wide && this != BallOutcome.noBall;
}

enum DismissalType {
  bowled,
  caught,
  lbw,
  runOut,
  stumped,
  hitWicket,
  retiredHurt,
}
