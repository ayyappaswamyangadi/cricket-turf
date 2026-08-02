import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/domain/entities/app_role.dart';
import '../../features/auth/presentation/providers/auth_providers.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/signup_screen.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/auth/presentation/screens/verify_email_screen.dart';
import '../../features/betting/presentation/screens/betting_history_screen.dart';
import '../../features/home/presentation/screens/home_screen.dart';
import '../../features/live_scoring/presentation/screens/live_scoring_screen.dart';
import '../../features/live_scoring/presentation/screens/toss_screen.dart';
import '../../features/matches/presentation/screens/create_match_screen.dart';
import '../../features/matches/presentation/screens/match_detail_screen.dart';
import '../../features/matches/presentation/screens/matches_screen.dart';
import '../../features/notifications/presentation/screens/notifications_screen.dart';
import '../../features/players/presentation/screens/admin_players_screen.dart';
import '../../features/players/presentation/screens/profile_screen.dart';
import '../../features/scoreboard/presentation/screens/scoreboard_screen.dart';
import '../../features/statistics/presentation/screens/statistics_screen.dart';
import '../../features/turf/presentation/screens/turf_screen.dart';
import 'app_shell.dart';
import 'route_names.dart';

const _adminOnlyRoutes = [
  RouteNames.adminPlayers,
  RouteNames.adminTurf,
  RouteNames.adminBets,
  RouteNames.adminReports,
];

/// Reused across GoRouter recreations (see [appRouterProvider]'s doc) so
/// notification-tap deep-linking (FcmClient._handleTap) always has a
/// stable BuildContext to navigate from, independent of auth-driven
/// router rebuilds.
final rootNavigatorKey = GlobalKey<NavigatorState>();

/// Rebuilt whenever auth state changes (Riverpod re-invokes this provider
/// when a watched provider's value changes), so the `redirect` closure
/// below always sees the current sign-in/role state without needing a
/// separate `refreshListenable` bridge — auth transitions are infrequent
/// enough that recreating the GoRouter instance is not a performance
/// concern for this app.
final appRouterProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authStateProvider);
  final role = ref.watch(currentRoleProvider);

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: RouteNames.splash,
    redirect: (context, state) {
      final loggingIn =
          state.matchedLocation == RouteNames.login ||
          state.matchedLocation == RouteNames.signup;

      if (authState.isLoading) {
        return state.matchedLocation == RouteNames.splash
            ? null
            : RouteNames.splash;
      }

      final user = authState.valueOrNull;
      final isSignedIn = user != null;
      if (!isSignedIn) {
        return loggingIn ? null : RouteNames.login;
      }

      // Blocks the rest of the app until the signup email link is
      // clicked — see VerifyEmailScreen's doc for how it un-blocks
      // itself (reload + invalidate authStateProvider) once verified.
      final needsVerification = !user.emailVerified;
      final onVerifyScreen = state.matchedLocation == RouteNames.verifyEmail;
      if (needsVerification && !onVerifyScreen) {
        return RouteNames.verifyEmail;
      }
      if (!needsVerification && onVerifyScreen) {
        return RouteNames.home;
      }

      if (loggingIn || state.matchedLocation == RouteNames.splash) {
        return needsVerification ? RouteNames.verifyEmail : RouteNames.home;
      }

      // Admin-only sections (turf rate config, bet creation, reports,
      // player roster management) — everyone else is bounced to /home.
      // Umpire-scoped routes (live scoring for a specific match) are
      // gated in M5 once matches/scoring screens exist, since that check
      // additionally needs the match's assigned umpireId, not just role.
      if (_adminOnlyRoutes.contains(state.matchedLocation) &&
          role != AppRole.admin) {
        return RouteNames.home;
      }

      return null;
    },
    routes: [
      GoRoute(
        path: RouteNames.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: RouteNames.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: RouteNames.signup,
        builder: (context, state) => const SignupScreen(),
      ),
      GoRoute(
        path: RouteNames.verifyEmail,
        builder: (context, state) => const VerifyEmailScreen(),
      ),
      GoRoute(
        path: RouteNames.createMatch,
        builder: (context, state) => const CreateMatchScreen(),
      ),
      GoRoute(
        path: RouteNames.matchDetail,
        builder: (context, state) =>
            MatchDetailScreen(matchId: state.pathParameters['matchId']!),
      ),
      GoRoute(
        path: RouteNames.adminPlayers,
        builder: (context, state) => const AdminPlayersScreen(),
      ),
      GoRoute(
        path: RouteNames.toss,
        builder: (context, state) =>
            TossScreen(matchId: state.pathParameters['matchId']!),
      ),
      GoRoute(
        path: RouteNames.liveScoring,
        builder: (context, state) =>
            LiveScoringScreen(matchId: state.pathParameters['matchId']!),
      ),
      GoRoute(
        path: RouteNames.scoreboard,
        builder: (context, state) =>
            ScoreboardScreen(matchId: state.pathParameters['matchId']!),
      ),
      GoRoute(
        path: RouteNames.betting,
        builder: (context, state) => const BettingHistoryScreen(),
      ),
      GoRoute(
        path: RouteNames.notifications,
        builder: (context, state) => const NotificationsScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.home,
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.matches,
                builder: (context, state) => const MatchesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.statistics,
                builder: (context, state) => const StatisticsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.turf,
                builder: (context, state) => const TurfScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.profile,
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
