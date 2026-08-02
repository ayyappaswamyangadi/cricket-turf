import { useNavigate, useParams } from "react-router-dom";
import { Box, Button, Card, CardContent, Chip, CircularProgress, Stack, Typography } from "@mui/material";
import ScoreboardOutlinedIcon from "@mui/icons-material/ScoreboardOutlined";
import { useMatchWithTeams } from "../../hooks/useMatchWithTeams";
import { isLive, isCompleted, matchStatusLabel } from "../../lib/matchStatus";
import { playerRoutes } from "../../routes";

/** Match info, both team rosters, and the final result if completed —
 * mirrors mobile's match_detail_screen.dart minus the umpire-only
 * actions (start toss / continue scoring / transfer umpire), which stay
 * mobile-only, and delete, which stays in the admin section. */
export default function MatchDetailPage() {
  const { matchId } = useParams<{ matchId: string }>();
  const navigate = useNavigate();
  const { match, teamA, teamB, loading } = useMatchWithTeams(matchId);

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

  return (
    <Box sx={{ maxWidth: 640 }}>
      <Typography variant="h5">{m.name}</Typography>
      <Typography variant="body2" color="text.secondary" sx={{ mt: 0.5 }}>
        {m.venue} • {m.date.toDate().toLocaleDateString()} • {m.overs} overs
      </Typography>
      <Chip sx={{ mt: 1.5 }} label={matchStatusLabel[m.status]} />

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

      {(isLive(m) || isCompleted(m)) && (
        <Button
          sx={{ mt: 3 }}
          variant="outlined"
          startIcon={<ScoreboardOutlinedIcon />}
          onClick={() => navigate(playerRoutes.scoreboard(m.id))}
        >
          View scoreboard
        </Button>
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
