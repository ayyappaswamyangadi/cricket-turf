/// Centralized route path constants. go_router route definitions and any
/// `context.go(...)`/`context.push(...)` calls should reference these rather
/// than string-literal paths, so a path rename is a one-file change.
class RouteNames {
  const RouteNames._();

  static const String splash = '/';
  static const String login = '/login';
  static const String signup = '/signup';
  static const String verifyEmail = '/verify-email';

  static const String home = '/home';
  static const String matches = '/matches';
  static const String createMatch = '/matches/new';
  static const String matchDetail = '/matches/:matchId';
  static const String statistics = '/statistics';
  static const String turf = '/turf';
  static const String profile = '/profile';

  static const String toss = '/matches/:matchId/toss';
  static const String liveScoring = '/matches/:matchId/scoring';
  static const String scoreboard = '/matches/:matchId/scoreboard';

  static const String betting = '/betting';
  static const String notifications = '/notifications';

  static const String adminPlayers = '/admin/players';
  static const String adminTurf = '/admin/turf';
  static const String adminBets = '/admin/bets';
  static const String adminReports = '/admin/reports';

  static String matchDetailPath(String matchId) => '/matches/$matchId';

  static String tossPath(String matchId) => '/matches/$matchId/toss';

  static String liveScoringPath(String matchId) =>
      '/matches/$matchId/scoring';

  static String scoreboardPath(String matchId) =>
      '/matches/$matchId/scoreboard';
}
