import { useState } from "react";
import { useNavigate, useParams } from "react-router-dom";
import {
  Box,
  Button,
  CircularProgress,
  ToggleButton,
  ToggleButtonGroup,
  Typography,
} from "@mui/material";
import CasinoOutlinedIcon from "@mui/icons-material/CasinoOutlined";
import { useMatchWithTeams } from "../../../hooks/useMatchWithTeams";
import { useRecordToss } from "../../../hooks/useRecordToss";
import { useCurrentPlayer } from "../../../hooks/useCurrentPlayer";
import { isProfileComplete } from "../../../lib/profileComplete";
import CompleteProfileDialog from "../../../components/CompleteProfileDialog";
import ErrorSnackbar from "../../../components/ErrorSnackbar";
import { liveScoringRoutes, playerRoutes } from "../../../routes";

type Decision = "bat" | "bowl";

/** Umpire taps through: toss winner -> bat or bowl. No typing — mirrors
 * mobile's toss_screen.dart. Recording the toss flips the match to
 * `live` and sets `battingFirstTeamId`/`currentInningsNo`; live scoring
 * then prompts for openers on first entry. Reachable by any signed-in
 * user (firestore.rules allows it while `umpireId` is still unset), same
 * as mobile — not gated to admin or a pre-assigned umpire. */
export default function TossPage() {
  const { matchId } = useParams<{ matchId: string }>();
  const navigate = useNavigate();
  const { match, teamA, teamB, loading } = useMatchWithTeams(matchId);
  const { data: currentPlayer, loading: playerLoading } = useCurrentPlayer();
  const recordToss = useRecordToss();

  const [winnerTeamId, setWinnerTeamId] = useState<string | null>(null);
  const [decision, setDecision] = useState<Decision | null>(null);
  const [flipping, setFlipping] = useState(false);
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);

  if (loading || playerLoading) {
    return (
      <Box sx={{ display: "flex", justifyContent: "center", mt: 6 }}>
        <CircularProgress />
      </Box>
    );
  }
  if (!match.data || !teamA.data || !teamB.data || !matchId) {
    return <Typography>Match not found.</Typography>;
  }
  // Defense-in-depth: a player who reaches this page directly (bypassing
  // MatchDetailPage's "Start toss" gate) must still complete their
  // profile before the match can be started.
  if (currentPlayer && !isProfileComplete(currentPlayer)) {
    return (
      <CompleteProfileDialog
        open
        player={currentPlayer}
        onCancel={() => navigate(playerRoutes.matchDetail(matchId))}
        onSaved={() => {}}
      />
    );
  }
  const a = teamA.data;
  const b = teamB.data;

  const flipCoin = async () => {
    if (flipping) return;
    setFlipping(true);
    setDecision(null);
    const result = Math.random() < 0.5 ? a.id : b.id;
    for (let i = 0; i < 8; i++) {
      await new Promise((resolve) => setTimeout(resolve, 90));
      setWinnerTeamId(i % 2 === 0 ? a.id : b.id);
    }
    setWinnerTeamId(result);
    setFlipping(false);
  };

  const submit = async () => {
    if (!winnerTeamId || !decision) return;
    setSubmitting(true);
    setError(null);
    const battingFirstTeamId = decision === "bat" ? winnerTeamId : winnerTeamId === a.id ? b.id : a.id;
    try {
      await recordToss(matchId, { winnerTeamId, decision, battingFirstTeamId });
      navigate(liveScoringRoutes.score(matchId), { replace: true });
    } catch (e) {
      setError(e instanceof Error ? e.message : "Failed to record the toss.");
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <Box sx={{ maxWidth: 480, mx: "auto", display: "flex", flexDirection: "column", gap: 3 }}>
      <Typography variant="h5">Toss</Typography>
      <ErrorSnackbar message={error} onClose={() => setError(null)} />

      <Box sx={{ textAlign: "center" }}>
        <Button
          variant="outlined"
          startIcon={flipping ? <CircularProgress size={18} /> : <CasinoOutlinedIcon />}
          disabled={flipping}
          onClick={flipCoin}
        >
          {flipping ? "Flipping…" : "Flip coin"}
        </Button>
        <Typography variant="body2" color="text.secondary" sx={{ mt: 1 }}>
          No physical coin needed — flip decides the winner fairly, right here.
        </Typography>
      </Box>

      <Box>
        <Typography variant="subtitle1" sx={{ mb: 1 }}>
          Who won the toss?
        </Typography>
        <ToggleButtonGroup
          exclusive
          fullWidth
          disabled={flipping}
          value={winnerTeamId}
          onChange={(_, v) => setWinnerTeamId(v)}
        >
          <ToggleButton value={a.id}>{a.name}</ToggleButton>
          <ToggleButton value={b.id}>{b.name}</ToggleButton>
        </ToggleButtonGroup>
      </Box>

      <Box>
        <Typography variant="subtitle1" sx={{ mb: 1 }}>
          Elected to?
        </Typography>
        <ToggleButtonGroup
          exclusive
          fullWidth
          disabled={flipping}
          value={decision}
          onChange={(_, v) => setDecision(v)}
        >
          <ToggleButton value="bat">Bat</ToggleButton>
          <ToggleButton value="bowl">Bowl</ToggleButton>
        </ToggleButtonGroup>
      </Box>

      <Button
        variant="contained"
        size="large"
        disabled={!winnerTeamId || !decision || submitting || flipping}
        onClick={submit}
      >
        {submitting ? <CircularProgress size={20} /> : "Start match"}
      </Button>
    </Box>
  );
}
