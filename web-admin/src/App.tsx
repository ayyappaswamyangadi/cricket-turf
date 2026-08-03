import { useMemo } from "react";
import { BrowserRouter, Navigate, Route, Routes } from "react-router-dom";
import { CssBaseline, ThemeProvider, useMediaQuery } from "@mui/material";
import { AuthProvider } from "./hooks/useAuth";
import { lightTheme, darkTheme } from "./theme/theme";
import AppLayout from "./components/AppLayout";
import PlayerLayout from "./components/PlayerLayout";
import LoginPage from "./pages/LoginPage";
import SignupPage from "./pages/SignupPage";
import VerifyEmailPage from "./pages/VerifyEmailPage";
import DashboardPage from "./pages/DashboardPage";
import MatchesPage from "./pages/MatchesPage";
import MatchCreatePage from "./pages/MatchCreatePage";
import MatchLogPage from "./pages/MatchLogPage";
import PlayersPage from "./pages/PlayersPage";
import TurfPage from "./pages/TurfPage";
import BetsPage from "./pages/BetsPage";
import ReportsPage from "./pages/ReportsPage";
import PlayerHomePage from "./pages/player/HomePage";
import PlayerMatchesPage from "./pages/player/MatchesPage";
import PlayerCreateMatchPage from "./pages/player/CreateMatchPage";
import PlayerMatchDetailPage from "./pages/player/MatchDetailPage";
import PlayerScoreboardPage from "./pages/player/ScoreboardPage";
import PlayerStatisticsPage from "./pages/player/StatisticsPage";
import PlayerTurfPage from "./pages/player/TurfPage";
import PlayerProfilePage from "./pages/player/ProfilePage";
import PlayerBettingPage from "./pages/player/BettingPage";
import PlayerNotificationsPage from "./pages/player/NotificationsPage";
import TossPage from "./pages/player/live-scoring/TossPage";
import LiveScoringPage from "./pages/player/live-scoring/LiveScoringPage";
import { RequireSignedIn } from "./components/RequireSignedIn";

export default function App() {
  const prefersDark = useMediaQuery("(prefers-color-scheme: dark)");
  const theme = useMemo(() => (prefersDark ? darkTheme : lightTheme), [prefersDark]);

  return (
    <ThemeProvider theme={theme}>
      <CssBaseline />
      <AuthProvider>
        <BrowserRouter>
          <Routes>
            <Route path="/login" element={<LoginPage />} />
            <Route path="/signup" element={<SignupPage />} />
            <Route path="/verify-email" element={<VerifyEmailPage />} />

            {/* Toss + live scoring: reachable from either the admin
                dashboard or the player section (see routes.ts), so these
                sit outside both role-gated layouts below — auth-only,
                same as mobile's equivalent screens. */}
            <Route element={<RequireSignedIn />}>
              <Route path="/match/:matchId/toss" element={<TossPage />} />
              <Route path="/match/:matchId/score" element={<LiveScoringPage />} />
            </Route>

            <Route element={<AppLayout />}>
              <Route path="/admin" element={<DashboardPage />} />
              <Route path="/admin/matches" element={<MatchesPage />} />
              <Route path="/admin/matches/new" element={<MatchCreatePage />} />
              <Route path="/admin/matches/:matchId" element={<MatchLogPage />} />
              <Route path="/admin/players" element={<PlayersPage />} />
              <Route path="/admin/turf" element={<TurfPage />} />
              <Route path="/admin/bets" element={<BetsPage />} />
              <Route path="/admin/reports" element={<ReportsPage />} />
            </Route>

            <Route element={<PlayerLayout />}>
              <Route path="/" element={<PlayerHomePage />} />
              <Route path="/matches" element={<PlayerMatchesPage />} />
              <Route path="/matches/new" element={<PlayerCreateMatchPage />} />
              <Route path="/matches/:matchId" element={<PlayerMatchDetailPage />} />
              <Route path="/matches/:matchId/scoreboard" element={<PlayerScoreboardPage />} />
              <Route path="/statistics" element={<PlayerStatisticsPage />} />
              <Route path="/turf" element={<PlayerTurfPage />} />
              <Route path="/profile" element={<PlayerProfilePage />} />
              <Route path="/betting" element={<PlayerBettingPage />} />
              <Route path="/notifications" element={<PlayerNotificationsPage />} />
            </Route>

            <Route path="*" element={<Navigate to="/" replace />} />
          </Routes>
        </BrowserRouter>
      </AuthProvider>
    </ThemeProvider>
  );
}
