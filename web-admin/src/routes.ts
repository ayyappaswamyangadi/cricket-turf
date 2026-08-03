/** Path constants for the player section — mirrors mobile's RouteNames,
 * kept in one place so a path rename is a one-file change. */
export const playerRoutes = {
  home: "/",
  matches: "/matches",
  createMatch: "/matches/new",
  matchDetail: (matchId: string) => `/matches/${matchId}`,
  scoreboard: (matchId: string) => `/matches/${matchId}/scoreboard`,
  statistics: "/statistics",
  turf: "/turf",
  profile: "/profile",
  betting: "/betting",
  notifications: "/notifications",
};

export const authRoutes = {
  login: "/login",
  signup: "/signup",
  verifyEmail: "/verify-email",
};

export const adminHome = "/admin";

/** Toss + live-scoring routes — reachable from either the admin
 * dashboard (MatchLogPage) or the player section (player/MatchDetailPage),
 * so these live outside both role-gated route groups in App.tsx rather
 * than under `playerRoutes`/`adminHome` (mirrors mobile, where these
 * screens aren't nested under any role-specific shell either — access is
 * enforced by firestore.rules, not client-side routing). */
export const liveScoringRoutes = {
  toss: (matchId: string) => `/match/${matchId}/toss`,
  score: (matchId: string) => `/match/${matchId}/score`,
};
