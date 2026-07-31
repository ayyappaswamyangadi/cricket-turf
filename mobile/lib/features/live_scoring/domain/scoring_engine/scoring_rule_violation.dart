/// Thrown by [ScoringEngine] when the umpire's tap doesn't make sense given
/// current state (e.g. recording a delivery after the innings already
/// ended, or a wicket without a replacement batsman chosen).
class ScoringRuleViolation implements Exception {
  const ScoringRuleViolation(this.message);

  final String message;

  @override
  String toString() => 'ScoringRuleViolation: $message';
}
