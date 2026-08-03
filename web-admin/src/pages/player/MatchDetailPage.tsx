import { useState } from "react";
import { useNavigate, useParams } from "react-router-dom";
import {
  Alert,
  Box,
  Button,
  Card,
  CardContent,
  Chip,
  CircularProgress,
  Dialog,
  DialogActions,
  DialogTitle,
  List,
  ListItemButton,
  ListItemText,
  Stack,
  Typography,
} from "@mui/material";
import ScoreboardOutlinedIcon from "@mui/icons-material/ScoreboardOutlined";
import SportsCricketIcon from "@mui/icons-material/SportsCricket";
import PlayCircleOutlineIcon from "@mui/icons-material/PlayCircleOutlineOutlined";
import SwapHorizIcon from "@mui/icons-material/SwapHoriz";
import { useMatchWithTeams } from "../../hooks/useMatchWithTeams";
import { useAuth } from "../../hooks/useAuth";
import { usePlayers } from "../../hooks/usePlayers";
import { useCurrentPlayer } from "../../hooks/useCurrentPlayer";
import { useTransferUmpire } from "../../hooks/useTransferUmpire";
import { useRestartMatch } from "../../hooks/useRestartMatch";
import { isLive, isPaused, isCompleted, matchStatusLabel } from "../../lib/matchStatus";
import { displayName } from "../../lib/playerName";
import { isProfileComplete } from "../../lib/profileComplete";
import { formatTimestampWithHint } from "../../lib/dateFormat";
import { playerRoutes, liveScoringRoutes } from "../../routes";
import CompleteProfileDialog from "../../components/CompleteProfileDialog";
import ErrorSnackbar from "../../components/ErrorSnackbar";
import type { Player } from "../../types/firestore";

/** Match info, both team rosters, and the final result if completed —
 * mirrors mobile's match_detail_screen.dart, including its umpire-scoped
 * actions (start toss / continue scoring / transfer umpiring). Delete
 * stays admin-only, in the admin section. */
export default function MatchDetailPage() {
  const { matchId } = useParams<{ matchId: string }>();
  const navigate = useNavigate();
  const { user, role } = useAuth();
  const { match, teamA, teamB, loading } = useMatchWithTeams(matchId);
  const { data: players } = usePlayers();
  const { data: currentPlayer } = useCurrentPlayer();
  const transferUmpire = useTransferUmpire();
  const restartMatch = useRestartMatch();
  const [transferOpen, setTransferOpen] = useState(false);
  const [restarting, setRestarting] = useState(false);
  const [restartError, setRestartError] = useState<string | null>(null);
  const [profileDialogOpen, setProfileDialogOpen] = useState(false);

  if (loading) {
    return (
      <Box sx={{ display: "flex", justifyContent: "center", mt: 6 }}>
        <CircularProgress />
      </Box>
    );
  }
  if (!match.data) {
    return <Typography>Match not found.</Typography>;
  }
  const m = match.data;

  const winnerName =
    m.result?.winnerTeamId === m.teamAId
      ? teamA.data?.name
      : m.result?.winnerTeamId === m.teamBId
        ? teamB.data?.name
        : undefined;

  // Umpiring is scoped per-match (matches.umpireId), not a standing
  // global role — matches firestore.rules' isUmpireForMatch, which
  // checks the same thing.
  const canScore = user != null && (role === "admin" || user.uid === m.umpireId);
  const canTransfer = user != null && m.status !== "completed" && canScore;
  const matchPlayers = players.filter((p) => m.playerIds.includes(p.id));
  const transferCandidates = matchPlayers.filter((p) => p.id !== m.umpireId);

  const handleTransfer = async (p: Player) => {
    setTransferOpen(false);
    if (!user) return;
    await transferUmpire(m.id, p.id, user.uid);
  };

  const handleStartToss = () => {
    if (!isProfileComplete(currentPlayer)) {
      setProfileDialogOpen(true);
      return;
    }
    navigate(liveScoringRoutes.toss(m.id));
  };

  const handleRestart = async () => {
    setRestarting(true);
    setRestartError(null);
    try {
      await restartMatch(m.id);
    } catch (e) {
      setRestartError(e instanceof Error ? e.message : "Failed to restart the match.");
    } finally {
      setRestarting(false);
    }
  };

  return (
    <Box sx={{ maxWidth: 640 }}>
      <Typography variant="h5">{m.name}</Typography>
      <Typography variant="body2" color="text.secondary" sx={{ mt: 0.5 }}>
        {m.venue} • {formatTimestampWithHint(m.date)} • {m.overs} overs
      </Typography>
      <Chip sx={{ mt: 1.5 }} label={matchStatusLabel[m.status]} color={isPaused(m) ? "error" : "default"} />

      {isPaused(m) && (
        <Alert severity="error" sx={{ mt: 2 }}>
          This match has been running for over an hour and has been paused. Ask admin to restart the match.
        </Alert>
      )}
      <ErrorSnackbar message={restartError} onClose={() => setRestartError(null)} />

      <Stack direction={{ xs: "column", sm: "row" }} spacing={2} sx={{ mt: 3 }}>
        <Card variant="outlined" sx={{ flex: 1 }}>
          <CardContent sx={{ textAlign: "center" }}>
            <Typography variant="subtitle1">{teamA.data?.name ?? "Team A"}</Typography>
            <Typography variant="body2" color="text.secondary">
              {teamA.data?.playerIds.length ?? 0} players
            </Typography>
          </CardContent>
        </Card>
        <Card variant="outlined" sx={{ flex: 1 }}>
          <CardContent sx={{ textAlign: "center" }}>
            <Typography variant="subtitle1">{teamB.data?.name ?? "Team B"}</Typography>
            <Typography variant="body2" color="text.secondary">
              {teamB.data?.playerIds.length ?? 0} players
            </Typography>
          </CardContent>
        </Card>
      </Stack>

      <Stack direction={{ xs: "column", sm: "row" }} spacing={1.5} sx={{ mt: 3 }}>
        {/* Umpire is picked later, at the openers step in live scoring —
            not before the toss — so starting the toss isn't gated on
            umpireId at all; any signed-in user can start it for a
            scheduled match (firestore.rules lets anyone signed in
            record the toss while umpireId is unset). */}
        {user != null && m.status === "scheduled" && (
          <Button
            variant="contained"
            startIcon={<SportsCricketIcon />}
            onClick={handleStartToss}
          >
            Start toss
          </Button>
        )}
        {canScore && isLive(m) && (
          <Button
            variant="contained"
            startIcon={<PlayCircleOutlineIcon />}
            onClick={() => navigate(liveScoringRoutes.score(m.id))}
          >
            Continue scoring
          </Button>
        )}
        {/* Only admin may restart a paused match — not even the assigned
            umpire, matching firestore.rules' block on that transition. */}
        {isPaused(m) && role === "admin" && (
          <Button
            variant="contained"
            color="error"
            startIcon={<PlayCircleOutlineIcon />}
            disabled={restarting}
            onClick={handleRestart}
          >
            {restarting ? <CircularProgress size={20} /> : "Restart match"}
          </Button>
        )}
        {(isLive(m) || isCompleted(m)) && (
          <Button
            variant="outlined"
            startIcon={<ScoreboardOutlinedIcon />}
            onClick={() => navigate(playerRoutes.scoreboard(m.id))}
          >
            View scoreboard
          </Button>
        )}
        {canTransfer && (
          <Button variant="outlined" startIcon={<SwapHorizIcon />} onClick={() => setTransferOpen(true)}>
            Transfer umpiring
          </Button>
        )}
      </Stack>

      <Dialog open={transferOpen} onClose={() => setTransferOpen(false)}>
        <DialogTitle>Transfer umpiring to</DialogTitle>
        <List dense sx={{ minWidth: 260 }}>
          {transferCandidates.length === 0 && (
            <Typography variant="body2" color="text.secondary" sx={{ px: 2, py: 1 }}>
              No other match players to hand umpiring to.
            </Typography>
          )}
          {transferCandidates.map((p) => (
            <ListItemButton key={p.id} onClick={() => handleTransfer(p)}>
              <ListItemText primary={displayName(p)} />
            </ListItemButton>
          ))}
        </List>
        <DialogActions>
          <Button onClick={() => setTransferOpen(false)}>Cancel</Button>
        </DialogActions>
      </Dialog>

      {currentPlayer && (
        <CompleteProfileDialog
          open={profileDialogOpen}
          player={currentPlayer}
          onCancel={() => setProfileDialogOpen(false)}
          onSaved={() => {
            setProfileDialogOpen(false);
            navigate(liveScoringRoutes.toss(m.id));
          }}
        />
      )}

      {isCompleted(m) && m.result && (
        <Card variant="outlined" sx={{ mt: 3, bgcolor: "primary.main", color: "primary.contrastText" }}>
          <CardContent>
            <Typography variant="overline">Result</Typography>
            <Typography variant="subtitle1" sx={{ fontWeight: "bold" }}>
              {winnerName ? `${winnerName} ${m.result.margin}` : m.result.margin}
            </Typography>
          </CardContent>
        </Card>
      )}
    </Box>
  );
}
