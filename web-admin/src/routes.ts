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
