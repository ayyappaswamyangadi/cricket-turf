import { useMemo, useState } from "react";
import { useNavigate } from "react-router-dom";
import {
  Box,
  Button,
  Chip,
  InputAdornment,
  List,
  ListItemButton,
  ListItemAvatar,
  ListItemText,
  Avatar,
  TextField,
  Typography,
} from "@mui/material";
import SearchIcon from "@mui/icons-material/Search";
import SportsCricketIcon from "@mui/icons-material/SportsCricket";
import AddIcon from "@mui/icons-material/Add";
import { useAuth } from "../../hooks/useAuth";
import { useMatches } from "../../hooks/useMatches";
import { usePlayers } from "../../hooks/usePlayers";
import { isLive, isPaused, isUpcoming, matchStatusLabel } from "../../lib/matchStatus";
import { formatTimestampWithHint } from "../../lib/dateFormat";
import { nameLookup } from "../../lib/playerName";
import { playerRoutes } from "../../routes";
import type { Match, MatchStatus } from "../../types/firestore";

const chipColor: Record<MatchStatus, "default" | "error" | "primary"> = {
  scheduled: "primary",
  toss_pending: "primary",
  live: "error",
  innings_break: "error",
  paused: "error",
  completed: "default",
  abandoned: "default",
};

const iconColor: Record<MatchStatus, "action" | "error" | "primary"> = {
  scheduled: "primary",
  toss_pending: "primary",
  live: "error",
  innings_break: "error",
  paused: "error",
  completed: "action",
  abandoned: "action",
};

function MatchRow({
  match,
  umpireName,
  viewerIncluded,
}: {
  match: Match;
  umpireName: (id: string | null | undefined) => string;
  viewerIncluded?: boolean;
}) {
  const navigate = useNavigate();
  const umpire = umpireName(match.umpireId);
  return (
    <ListItemButton onClick={() => navigate(playerRoutes.matchDetail(match.id))}>
      <ListItemAvatar>
        <Avatar sx={{ bgcolor: "action.hover" }}>
          <SportsCricketIcon color={iconColor[match.status]} />
        </Avatar>
      </ListItemAvatar>
      <ListItemText
        primary={match.name}
        secondary={`${match.venue} • ${formatTimestampWithHint(match.date)} • ${match.overs} overs${umpire ? ` • Umpire: ${umpire}` : ""}`}
      />
      <Box sx={{ display: "flex", flexDirection: "column", alignItems: "flex-end", gap: 0.5 }}>
        <Chip size="small" label={matchStatusLabel[match.status]} color={chipColor[match.status]} variant="outlined" />
        {viewerIncluded !== undefined && (
          <Chip
            size="small"
            label={viewerIncluded ? "You're in" : "Not in this match"}
            variant="outlined"
            color={viewerIncluded ? "success" : "default"}
          />
        )}
      </Box>
    </ListItemButton>
  );
}

const includesViewer = (m: Match, uid: string) => m.playerIds.includes(uid) || m.umpireId === uid;

/** Search + Live/Upcoming/Past sections, "New match" entry point —
 * mirrors mobile's matches_screen.dart. Non-admins only ever see matches
 * they're actually part of (as a player or the assigned umpire); admins
 * see everything, with a per-row indicator of whether they're in it too. */
export default function MatchesPage() {
  const navigate = useNavigate();
  const { data: matches } = useMatches();
  const { data: players } = usePlayers();
  const { user, role } = useAuth();
  const isAdmin = role === "admin";
  const [q, setQ] = useState("");
  const umpireName = useMemo(() => nameLookup(players), [players]);

  const visibleMatches = useMemo(() => {
    if (isAdmin || !user) return matches;
    return matches.filter((m) => includesViewer(m, user.uid));
  }, [matches, isAdmin, user]);

  const filtered = useMemo(() => {
    if (!q.trim()) return visibleMatches;
    const needle = q.toLowerCase();
    return visibleMatches.filter(
      (m) => m.name.toLowerCase().includes(needle) || m.venue.toLowerCase().includes(needle),
    );
  }, [visibleMatches, q]);

  const live = filtered.filter((m) => isLive(m) || isPaused(m));
  const upcoming = filtered.filter(isUpcoming);
  const past = filtered.filter((m) => !isLive(m) && !isPaused(m) && !isUpcoming(m));

  return (
    <Box>
      <Box sx={{ display: "flex", gap: 2, mb: 2, alignItems: "center" }}>
        <TextField
          fullWidth
          size="small"
          placeholder="Search by match name or venue"
          value={q}
          onChange={(e) => setQ(e.target.value)}
          slotProps={{
            input: {
              startAdornment: (
                <InputAdornment position="start">
                  <SearchIcon fontSize="small" />
                </InputAdornment>
              ),
            },
          }}
        />
        <Button
          variant="contained"
          startIcon={<AddIcon />}
          sx={{ whiteSpace: "nowrap" }}
          onClick={() => navigate(playerRoutes.createMatch)}
        >
          New match
        </Button>
      </Box>

      {filtered.length === 0 && (
        <Typography variant="body2" color="text.secondary">
          {q ? `No matches found for "${q}".` : "No matches yet — create the first one."}
        </Typography>
      )}

      {live.length > 0 && (
        <>
          <Typography variant="overline" color="text.secondary">
            Live
          </Typography>
          <List dense>{live.map((m) => <MatchRow key={m.id} match={m} umpireName={umpireName} viewerIncluded={isAdmin && user ? includesViewer(m, user.uid) : undefined} />)}</List>
        </>
      )}
      {upcoming.length > 0 && (
        <>
          <Typography variant="overline" color="text.secondary">
            Upcoming
          </Typography>
          <List dense>{upcoming.map((m) => <MatchRow key={m.id} match={m} umpireName={umpireName} viewerIncluded={isAdmin && user ? includesViewer(m, user.uid) : undefined} />)}</List>
        </>
      )}
      {past.length > 0 && (
        <>
          <Typography variant="overline" color="text.secondary">
            Past
          </Typography>
          <List dense>{past.map((m) => <MatchRow key={m.id} match={m} umpireName={umpireName} viewerIncluded={isAdmin && user ? includesViewer(m, user.uid) : undefined} />)}</List>
        </>
      )}
    </Box>
  );
}
