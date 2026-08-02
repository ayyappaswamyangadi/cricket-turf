/// Root Firestore collection names, kept in one place so a typo can't
/// silently create a sibling collection. Mirrors shared/firestore-schema.md.
class FirestorePaths {
  const FirestorePaths._();

  static const String players = 'players';
  static const String matches = 'matches';
  static const String innings = 'innings';
  static const String balls = 'balls';
  static const String teams = 'teams';
  static const String bets = 'bets';
  static const String payments = 'payments';
  static const String turf = 'turf';
  static const String statistics = 'statistics';
  static const String notifications = 'notifications';

  /// Subcollection of `matches/{matchId}` — append-only umpire
  /// assignment/transfer audit trail.
  static const String umpireLog = 'umpireLog';
}
