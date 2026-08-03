import { useNavigate } from "react-router-dom";
import {
  Box,
  Card,
  CardActionArea,
  CardContent,
  List,
  ListItemButton,
  ListItemAvatar,
  ListItemText,
  Avatar,
  Stack,
  Typography,
} from "@mui/material";
import AddCircleOutlineIcon from "@mui/icons-material/AddCircleOutlineOutlined";
import ChevronRightIcon from "@mui/icons-material/ChevronRight";
import { useAuth } from "../../hooks/useAuth";
import { useMatches } from "../../hooks/useMatches";
import { usePlayers } from "../../hooks/usePlayers";
import { useStatistics } from "../../hooks/useStatistics";
import { isLive, isPaused, isUpcoming, isCompleted } from "../../lib/matchStatus";
import { nameLookup } from "../../lib/playerName";
import { formatTimestampWithHint } from "../../lib/dateFormat";
import { playerRoutes } from "../../routes";
import type { Match } from "../../types/firestore";

function MatchCard({ match, live }: { match: Match; live?: boolean }) {
  const navigate = useNavigate();
  return (
    <Card
      variant="outlined"
      sx={live ? { bgcolor: "error.main", color: "error.contrastText" } : undefined}
    >
      <CardActionArea onClick={() => navigate(playerRoutes.matchDetail(match.id))}>
        <CardContent>
          <Typography variant="subtitle1">
            {match.name}
            {live ? " — LIVE" : ""}
          </Typography>
          <Typography variant="body2" sx={live ? undefined : { color: "text.secondary" }}>
            {match.venue} • {formatTimestampWithHint(match.date)}
          </Typography>
        </CardContent>
      </CardActionArea>
    </Card>
  );
}

/** Live match banner, upcoming/recent match, top performers, and a
 * leaderboard preview — mirrors mobile's home_screen.dart. PlayerLayout
 * already redirects admins away from this route, so every viewer here is
 * a non-admin — only matches they're a player or the assigned umpire in
 * should ever surface. */
export default function HomePage() {
  const navigate = useNavigate();
  const { data: matches, loading } = useMatches();
  const { data: players } = usePlayers();
  const { data: stats } = useStatistics("overall");
  const { user } = useAuth();
  const nameOf = nameLookup(players);

  if (loading) return null;

  const myMatches = user
    ? matches.filter((m) => m.playerIds.includes(user.uid) || m.umpireId === user.uid)
    : matches;

  const live = myMatches.filter((m) => isLive(m) || isPaused(m));
  const upcoming = myMatches.filter(isUpcoming);
  const recent = myMatches.filter(isCompleted);

  const topScorer = stats?.mostRuns?.[0];
  const topBowler = stats?.mostWickets?.[0];
  const top3 = stats?.mostRuns?.slice(0, 3) ?? [];

  return (
    <Box sx={{ display: "flex", flexDirection: "column", gap: 3 }}>
      {live.length > 0 && <MatchCard match={live[0]} live />}

      <Box>
        <Typography variant="subtitle1" sx={{ mb: 1 }}>
          Upcoming match
        </Typography>
        {upcoming.length === 0 ? (
          <Typography variant="body2" color="text.secondary">
            No upcoming matches.
          </Typography>
        ) : (
          <MatchCard match={upcoming[0]} />
        )}
      </Box>

      <Box>
        <Typography variant="subtitle1" sx={{ mb: 1 }}>
          Recent match
        </Typography>
        {recent.length === 0 ? (
          <Typography variant="body2" color="text.secondary">
            No completed matches yet.
          </Typography>
        ) : (
          <MatchCard match={recent[0]} />
        )}
      </Box>

      {(topScorer || topBowler) && (
        <Card variant="outlined">
          <CardContent>
            <Stack direction="row" sx={{ justifyContent: "space-around" }}>
              {topScorer && (
                <Box sx={{ textAlign: "center" }}>
                  <Typography variant="body2" color="text.secondary">
                    Top scorer
                  </Typography>
                  <Typography variant="subtitle1">{nameOf(topScorer.playerId)}</Typography>
                  <Typography variant="body2">{topScorer.value} runs</Typography>
                </Box>
              )}
              {topBowler && (
                <Box sx={{ textAlign: "center" }}>
                  <Typography variant="body2" color="text.secondary">
                    Top bowler
                  </Typography>
                  <Typography variant="subtitle1">{nameOf(topBowler.playerId)}</Typography>
                  <Typography variant="body2">{topBowler.value} wkts</Typography>
                </Box>
              )}
            </Stack>
          </CardContent>
        </Card>
      )}

      {top3.length > 0 && (
        <Card variant="outlined">
          <CardContent sx={{ pb: 0 }}>
            <Stack direction="row" sx={{ justifyContent: "space-between", alignItems: "center" }}>
              <Typography variant="subtitle1">Leaderboard — Most Runs</Typography>
              <Typography
                variant="button"
                sx={{ cursor: "pointer", color: "primary.main" }}
                onClick={() => navigate(playerRoutes.statistics)}
              >
                See all
              </Typography>
            </Stack>
          </CardContent>
          <List>
            {top3.map((entry, i) => (
              <ListItemButton key={entry.playerId} disableRipple sx={{ cursor: "default" }}>
                <ListItemAvatar>
                  <Avatar>{i + 1}</Avatar>
                </ListItemAvatar>
                <ListItemText primary={nameOf(entry.playerId)} />
                <Typography variant="body2">{entry.value} runs</Typography>
              </ListItemButton>
            ))}
          </List>
        </Card>
      )}

      <Card variant="outlined">
        <CardActionArea onClick={() => navigate(playerRoutes.createMatch)}>
          <CardContent sx={{ display: "flex", alignItems: "center", gap: 1.5 }}>
            <AddCircleOutlineIcon color="action" />
            <Typography sx={{ flexGrow: 1 }}>Create match</Typography>
            <ChevronRightIcon color="action" />
          </CardContent>
        </CardActionArea>
      </Card>
    </Box>
  );
}
