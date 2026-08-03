import { useEffect, useMemo, useState } from "react";
import { useNavigate, useParams, Link as RouterLink } from "react-router-dom";
import {
  Alert,
  Box,
  Breadcrumbs,
  Button,
  Card,
  CardContent,
  Chip,
  CircularProgress,
  Dialog,
  DialogActions,
  DialogContent,
  DialogContentText,
  DialogTitle,
  Divider,
  Link,
  List,
  ListItemButton,
  ListItemText,
  MenuItem,
  Snackbar,
  Stack,
  Table,
  TableBody,
  TableCell,
  TableContainer,
  TableHead,
  TableRow,
  TextField,
  Typography,
} from "@mui/material";
import EditIcon from "@mui/icons-material/EditOutlined";
import DeleteIcon from "@mui/icons-material/DeleteOutlined";
import SportsCricketIcon from "@mui/icons-material/SportsCricket";
import PlayCircleOutlineIcon from "@mui/icons-material/PlayCircleOutlineOutlined";
import SwapHorizIcon from "@mui/icons-material/SwapHoriz";
import { useMatchLog } from "../hooks/useMatchLog";
import { usePlayers } from "../hooks/usePlayers";
import { useUpdateMatch } from "../hooks/useUpdateMatch";
import { useDeleteMatch } from "../hooks/useDeleteMatch";
import { useAuth } from "../hooks/useAuth";
import { useTransferUmpire } from "../hooks/useTransferUmpire";
import { useUpdateToss } from "../hooks/useUpdateToss";
import { useUpdateTeam } from "../hooks/useUpdateTeam";
import { useRestartMatch } from "../hooks/useRestartMatch";
import { isLive } from "../lib/matchStatus";
import { displayName } from "../lib/playerName";
import {
  DATE_FORMAT_HINT,
  formatTimestampDateTime,
  formatTimestampWithHint,
} from "../lib/dateFormat";
import { liveScoringRoutes } from "../routes";
import InningsScorecard from "../components/InningsScorecard";
import type { Player, Team } from "../types/firestore";

const statusColor: Record<string, "default" | "success" | "warning" | "error"> = {
  scheduled: "default",
  toss_pending: "warning",
  live: "error",
  innings_break: "warning",
  paused: "error",
  completed: "success",
  abandoned: "default",
};

function toDateInputValue(date: Date): string {
  const tzOffset = date.getTimezoneOffset() * 60000;
  return new Date(date.getTime() - tzOffset).toISOString().slice(0, 10);
}

/** Everything the admin needs to audit — and now edit — one match: who
 * created it, both rosters, the toss, the full umpire assignment/
 * transfer history, each innings' full scorecard (batting, bowling,
 * fall of wickets, ball-by-ball with run-correction), and inline
 * editing of the match's own details/result. */
export default function MatchLogPage() {
  const { matchId } = useParams<{ matchId: string }>();
  const navigate = useNavigate();
  const { match, teamA, teamB, innings1, innings2, umpireLog, loading } =
    useMatchLog(matchId);
  const { data: players } = usePlayers();
  const updateMatch = useUpdateMatch();
  const deleteMatch = useDeleteMatch();
  const { user } = useAuth();
  const transferUmpire = useTransferUmpire();
  const updateToss = useUpdateToss();
  const updateTeam = useUpdateTeam();
  const restartMatch = useRestartMatch();
  const [transferOpen, setTransferOpen] = useState(false);
  const [restarting, setRestarting] = useState(false);

  const nameOf = (playerId: string | null | undefined) => {
    if (!playerId) return "—";
    const player = players.find((p) => p.id === playerId);
    return player ? player.nickname || player.name : playerId;
  };

  const [editing, setEditing] = useState(false);
  const [saving, setSaving] = useState(false);
  const [deleteOpen, setDeleteOpen] = useState(false);
  const [deleting, setDeleting] = useState(false);
  const [snack, setSnack] = useState<{ message: string; severity: "success" | "error" } | null>(
    null,
  );

  const [name, setName] = useState("");
  const [venue, setVenue] = useState("");
  const [date, setDate] = useState("");
  const [overs, setOvers] = useState(0);
  const [winnerTeamId, setWinnerTeamId] = useState<string>("");
  const [margin, setMargin] = useState("");
  const [playerOfMatchId, setPlayerOfMatchId] = useState<string>("");
  const [tossWinnerTeamId, setTossWinnerTeamId] = useState<string>("");
  const [tossDecision, setTossDecision] = useState<"bat" | "bowl" | "">("");
  const [teamAName, setTeamAName] = useState("");
  const [teamBName, setTeamBName] = useState("");

  const m = match.data;

  useEffect(() => {
    if (!m) return;
    setName(m.name);
    setVenue(m.venue);
    setDate(toDateInputValue(m.date.toDate()));
    setOvers(m.overs);
    setWinnerTeamId(m.result?.winnerTeamId ?? "");
    setMargin(m.result?.margin ?? "");
    setPlayerOfMatchId(m.result?.playerOfMatchId ?? "");
    setTossWinnerTeamId(m.toss?.winnerTeamId ?? "");
    setTossDecision(m.toss?.decision ?? "");
  }, [m]);

  useEffect(() => {
    if (teamA.data) setTeamAName(teamA.data.name);
    if (teamB.data) setTeamBName(teamB.data.name);
  }, [teamA.data, teamB.data]);

  const allMatchPlayers = useMemo(
    () => [...(teamA.data?.playerIds ?? []), ...(teamB.data?.playerIds ?? [])],
    [teamA.data, teamB.data],
  );
  const transferCandidates = useMemo(
    () => players.filter((p) => allMatchPlayers.includes(p.id) && p.id !== m?.umpireId),
    [players, allMatchPlayers, m?.umpireId],
  );

  if (loading) {
    return (
      <Box sx={{ display: "flex", justifyContent: "center", mt: 6 }}>
        <CircularProgress />
      </Box>
    );
  }

  if (!m) {
    return <Typography>Match not found.</Typography>;
  }

  const handleSave = async () => {
    setSaving(true);
    try {
      await updateMatch(m.id, {
        name: name.trim(),
        venue: venue.trim(),
        date: new Date(`${date}T00:00:00`),
        overs,
        result: winnerTeamId
          ? { winnerTeamId, margin: margin.trim(), playerOfMatchId: playerOfMatchId || null }
          : null,
      });
      if (tossWinnerTeamId && tossDecision) {
        await updateToss(m.id, m.teamAId, m.teamBId, {
          winnerTeamId: tossWinnerTeamId,
          decision: tossDecision,
        });
      }
      if (teamA.data && teamAName.trim() && teamAName.trim() !== teamA.data.name) {
        await updateTeam(teamA.data.id, teamAName.trim());
      }
      if (teamB.data && teamBName.trim() && teamBName.trim() !== teamB.data.name) {
        await updateTeam(teamB.data.id, teamBName.trim());
      }
      setEditing(false);
      setSnack({ message: "Match updated.", severity: "success" });
    } catch (e) {
      setSnack({
        message: e instanceof Error ? e.message : "Failed to save changes.",
        severity: "error",
      });
    } finally {
      setSaving(false);
    }
  };

  const handleDelete = async () => {
    setDeleting(true);
    try {
      await deleteMatch([{ id: m.id }]);
      navigate("/admin/matches");
    } catch (e) {
      setSnack({
        message: e instanceof Error ? e.message : "Failed to delete match.",
        severity: "error",
      });
      setDeleting(false);
      setDeleteOpen(false);
    }
  };

  const handleTransfer = async (p: Player) => {
    setTransferOpen(false);
    if (!user) return;
    try {
      await transferUmpire(m.id, p.id, user.uid);
    } catch (e) {
      setSnack({
        message: e instanceof Error ? e.message : "Failed to transfer umpiring.",
        severity: "error",
      });
    }
  };

  const handleRestart = async () => {
    setRestarting(true);
    try {
      await restartMatch(m.id);
      setSnack({ message: "Match restarted.", severity: "success" });
    } catch (e) {
      setSnack({
        message: e instanceof Error ? e.message : "Failed to restart the match.",
        severity: "error",
      });
    } finally {
      setRestarting(false);
    }
  };

  return (
    <Box>
      <Breadcrumbs sx={{ mb: 2 }}>
        <Link component={RouterLink} to="/admin/matches" underline="hover">
          Matches
        </Link>
        <Typography color="text.primary">{m.name}</Typography>
      </Breadcrumbs>

      <Box sx={{ display: "flex", alignItems: "center", gap: 2, mb: 1, flexWrap: "wrap" }}>
        <Typography variant="h5">{m.name}</Typography>
        <Chip label={m.status.replace("_", " ")} color={statusColor[m.status] ?? "default"} size="small" />
        <Box sx={{ flexGrow: 1 }} />
        {!editing && (
          <Button size="small" startIcon={<EditIcon />} onClick={() => setEditing(true)}>
            Edit
          </Button>
        )}
        <Button
          size="small"
          color="error"
          startIcon={<DeleteIcon />}
          onClick={() => setDeleteOpen(true)}
        >
          Delete match
        </Button>
      </Box>

      {!editing && (
        <Typography variant="body2" color="text.secondary" sx={{ mb: 2 }}>
          {m.venue} • {formatTimestampWithHint(m.date)} • {m.overs} overs • created by{" "}
          {nameOf(m.createdBy)} on {formatTimestampDateTime(m.createdAt)}
        </Typography>
      )}

      {m.status === "paused" && (
        <Alert severity="error" sx={{ mb: 2 }}>
          This match has been running for over an hour and has been paused. Ask admin to restart the match.
        </Alert>
      )}

      {/* Admin can always toss/score/transfer — mirrors mobile's canScore
          (authUser.role == admin), and matches firestore.rules' isAdmin()
          bypass on every write these actions make. Admins never see
          player/MatchDetailPage.tsx (PlayerLayout redirects them to
          /admin), so this is their only entry point to these actions. */}
      <Stack direction="row" spacing={1.5} sx={{ mb: 3, flexWrap: "wrap" }}>
        {m.status === "scheduled" && (
          <Button
            variant="contained"
            size="small"
            startIcon={<SportsCricketIcon />}
            onClick={() => navigate(liveScoringRoutes.toss(m.id))}
          >
            Start toss
          </Button>
        )}
        {isLive(m) && (
          <Button
            variant="contained"
            size="small"
            startIcon={<PlayCircleOutlineIcon />}
            onClick={() => navigate(liveScoringRoutes.score(m.id))}
          >
            Continue scoring
          </Button>
        )}
        {/* Only admin may restart a paused match — not even the assigned
            umpire, matching firestore.rules' block on that transition.
            Admin always lands here (never the player-side MatchDetailPage). */}
        {m.status === "paused" && (
          <Button
            variant="contained"
            size="small"
            color="error"
            startIcon={<PlayCircleOutlineIcon />}
            disabled={restarting}
            onClick={handleRestart}
          >
            {restarting ? "Restarting…" : "Restart match"}
          </Button>
        )}
        {m.status !== "completed" && (
          <Button
            variant="outlined"
            size="small"
            startIcon={<SwapHorizIcon />}
            onClick={() => setTransferOpen(true)}
          >
            Transfer umpiring
          </Button>
        )}
      </Stack>

      {editing && (
        <Card sx={{ mb: 3 }}>
          <CardContent>
            <Typography variant="overline" color="text.secondary" sx={{ mb: 1, display: "block" }}>
              Edit match details
            </Typography>
            <Stack direction="row" spacing={2} sx={{ flexWrap: "wrap", mb: 2 }}>
              <TextField
                label="Name"
                size="small"
                value={name}
                onChange={(e) => setName(e.target.value)}
              />
              <TextField
                label="Venue"
                size="small"
                value={venue}
                onChange={(e) => setVenue(e.target.value)}
              />
              <TextField
                label={`Date ${DATE_FORMAT_HINT}`}
                type="date"
                size="small"
                value={date}
                onChange={(e) => setDate(e.target.value)}
                slotProps={{ inputLabel: { shrink: true } }}
              />
              <TextField
                label="Overs"
                type="number"
                size="small"
                value={overs}
                onChange={(e) => setOvers(Number(e.target.value))}
                sx={{ width: 100 }}
              />
            </Stack>
            <Typography variant="overline" color="text.secondary" sx={{ mb: 1, display: "block" }}>
              Team names
            </Typography>
            <Stack direction="row" spacing={2} sx={{ flexWrap: "wrap", mb: 2 }}>
              <TextField
                label="Team A name"
                size="small"
                value={teamAName}
                onChange={(e) => setTeamAName(e.target.value)}
              />
              <TextField
                label="Team B name"
                size="small"
                value={teamBName}
                onChange={(e) => setTeamBName(e.target.value)}
              />
            </Stack>
            <Typography variant="overline" color="text.secondary" sx={{ mb: 1, display: "block" }}>
              Toss
            </Typography>
            <Stack direction="row" spacing={2} sx={{ flexWrap: "wrap", mb: 2 }}>
              <TextField
                select
                label="Won by"
                size="small"
                value={tossWinnerTeamId}
                onChange={(e) => setTossWinnerTeamId(e.target.value)}
                sx={{ minWidth: 160 }}
              >
                <MenuItem value="">Not tossed yet</MenuItem>
                <MenuItem value={m.teamAId}>{teamA.data?.name ?? "Team A"}</MenuItem>
                <MenuItem value={m.teamBId}>{teamB.data?.name ?? "Team B"}</MenuItem>
              </TextField>
              <TextField
                select
                label="Elected to"
                size="small"
                value={tossDecision}
                onChange={(e) => setTossDecision(e.target.value as "bat" | "bowl")}
                disabled={!tossWinnerTeamId}
                sx={{ minWidth: 140 }}
              >
                <MenuItem value="bat">Bat</MenuItem>
                <MenuItem value="bowl">Bowl</MenuItem>
              </TextField>
            </Stack>
            {m.status !== "scheduled" && m.status !== "toss_pending" && (
              <Typography variant="caption" color="text.secondary" sx={{ mb: 2, display: "block" }}>
                Correcting the toss after play has started relabels which team is shown as
                batting/bowling in each innings, but doesn't rewrite already-recorded deliveries —
                the players who actually batted or bowled stay exactly as scored.
              </Typography>
            )}
            <Typography variant="overline" color="text.secondary" sx={{ mb: 1, display: "block" }}>
              Result
            </Typography>
            <Stack direction="row" spacing={2} sx={{ flexWrap: "wrap", mb: 2 }}>
              <TextField
                select
                label="Winner"
                size="small"
                value={winnerTeamId}
                onChange={(e) => setWinnerTeamId(e.target.value)}
                sx={{ minWidth: 160 }}
              >
                <MenuItem value="">No result yet</MenuItem>
                <MenuItem value={m.teamAId}>{teamA.data?.name ?? "Team A"}</MenuItem>
                <MenuItem value={m.teamBId}>{teamB.data?.name ?? "Team B"}</MenuItem>
              </TextField>
              <TextField
                label="Margin"
                size="small"
                placeholder="e.g. won by 24 runs"
                value={margin}
                onChange={(e) => setMargin(e.target.value)}
                disabled={!winnerTeamId}
                sx={{ minWidth: 220 }}
              />
              <TextField
                select
                label="Player of the match"
                size="small"
                value={playerOfMatchId}
                onChange={(e) => setPlayerOfMatchId(e.target.value)}
                disabled={!winnerTeamId}
                sx={{ minWidth: 200 }}
              >
                <MenuItem value="">—</MenuItem>
                {allMatchPlayers.map((id) => (
                  <MenuItem key={id} value={id}>
                    {nameOf(id)}
                  </MenuItem>
                ))}
              </TextField>
            </Stack>
            <Stack direction="row" spacing={1}>
              <Button variant="contained" onClick={handleSave} disabled={saving}>
                {saving ? <CircularProgress size={18} /> : "Save"}
              </Button>
              <Button onClick={() => setEditing(false)} disabled={saving}>
                Cancel
              </Button>
            </Stack>
          </CardContent>
        </Card>
      )}

      {m.result && !editing && (
        <Card sx={{ mb: 3 }}>
          <CardContent>
            <Typography variant="overline" color="text.secondary">
              Result
            </Typography>
            <Typography variant="h6">
              {m.result.winnerTeamId === m.teamAId
                ? teamA.data?.name
                : m.result.winnerTeamId === m.teamBId
                  ? teamB.data?.name
                  : ""}{" "}
              {m.result.margin}
            </Typography>
            {m.result.playerOfMatchId && (
              <Typography variant="body2" color="text.secondary">
                Player of the match: {nameOf(m.result.playerOfMatchId)}
              </Typography>
            )}
          </CardContent>
        </Card>
      )}

      <Card sx={{ mb: 3 }}>
        <CardContent>
          <Typography variant="overline" color="text.secondary">
            Toss
          </Typography>
          <Typography variant="body1">
            {m.toss
              ? `${
                  m.toss.winnerTeamId === m.teamAId ? teamA.data?.name : teamB.data?.name
                } won the toss, chose to ${m.toss.decision}`
              : "Not tossed yet."}
          </Typography>
        </CardContent>
      </Card>

      <Box sx={{ display: "flex", gap: 3, flexWrap: "wrap", mb: 3 }}>
        <TeamRosterCard team={teamA.data} nameOf={nameOf} />
        <TeamRosterCard team={teamB.data} nameOf={nameOf} />
      </Box>

      <Card sx={{ mb: 3 }}>
        <CardContent>
          <Typography variant="overline" color="text.secondary">
            Umpire log
          </Typography>
          <TableContainer>
            <Table size="small">
              <TableHead>
                <TableRow>
                  <TableCell>When {DATE_FORMAT_HINT}</TableCell>
                  <TableCell>Umpire</TableCell>
                  <TableCell>Action</TableCell>
                  <TableCell>Assigned by</TableCell>
                </TableRow>
              </TableHead>
              <TableBody>
                {umpireLog.data.length === 0 && (
                  <TableRow>
                    <TableCell colSpan={4}>
                      <Typography variant="body2" color="text.secondary">
                        No umpire log entries yet.
                      </Typography>
                    </TableCell>
                  </TableRow>
                )}
                {umpireLog.data.map((entry) => (
                  <TableRow key={entry.id}>
                    <TableCell>{formatTimestampDateTime(entry.assignedAt)}</TableCell>
                    <TableCell>{nameOf(entry.umpireId)}</TableCell>
                    <TableCell>
                      <Chip
                        label={entry.action === "initial" ? "Initial" : "Transfer"}
                        size="small"
                        color={entry.action === "initial" ? "default" : "warning"}
                      />
                    </TableCell>
                    <TableCell>{nameOf(entry.assignedBy)}</TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          </TableContainer>
        </CardContent>
      </Card>

      <Divider sx={{ mb: 3 }} />
      <Typography variant="h6" sx={{ mb: 2 }}>
        Scorecard
      </Typography>
      <Stack spacing={3}>
        <InningsScorecard
          matchId={m.id}
          inningsId={`${m.id}_1`}
          label="Innings 1"
          summary={innings1.data}
          battingTeamName={
            innings1.data?.battingTeamId === m.teamAId ? teamA.data?.name : teamB.data?.name
          }
          totalOvers={m.overs}
          squadSize={
            innings1.data?.battingTeamId === m.teamAId
              ? teamA.data?.playerIds.length ?? 11
              : teamB.data?.playerIds.length ?? 11
          }
          battingPlayerIds={
            (innings1.data?.battingTeamId === m.teamAId ? teamA.data?.playerIds : teamB.data?.playerIds) ?? []
          }
          bowlingPlayerIds={
            (innings1.data?.battingTeamId === m.teamAId ? teamB.data?.playerIds : teamA.data?.playerIds) ?? []
          }
          nameOf={nameOf}
        />
        <InningsScorecard
          matchId={m.id}
          inningsId={`${m.id}_2`}
          label="Innings 2"
          summary={innings2.data}
          battingTeamName={
            innings2.data?.battingTeamId === m.teamAId ? teamA.data?.name : teamB.data?.name
          }
          totalOvers={m.overs}
          squadSize={
            innings2.data?.battingTeamId === m.teamAId
              ? teamA.data?.playerIds.length ?? 11
              : teamB.data?.playerIds.length ?? 11
          }
          battingPlayerIds={
            (innings2.data?.battingTeamId === m.teamAId ? teamA.data?.playerIds : teamB.data?.playerIds) ?? []
          }
          bowlingPlayerIds={
            (innings2.data?.battingTeamId === m.teamAId ? teamB.data?.playerIds : teamA.data?.playerIds) ?? []
          }
          nameOf={nameOf}
        />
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

      <Dialog open={deleteOpen} onClose={() => (!deleting ? setDeleteOpen(false) : undefined)}>
        <DialogTitle>Delete this match?</DialogTitle>
        <DialogContent>
          <DialogContentText>
            Permanently deletes "{m.name}" and its scoring data. If this match was completed,
            everyone's career stats, leaderboards, and turf dues from it are reversed too.
            This cannot be undone.
          </DialogContentText>
        </DialogContent>
        <DialogActions>
          <Button onClick={() => setDeleteOpen(false)} disabled={deleting}>
            Cancel
          </Button>
          <Button color="error" onClick={handleDelete} disabled={deleting}>
            {deleting ? <CircularProgress size={18} /> : "Delete"}
          </Button>
        </DialogActions>
      </Dialog>

      <Snackbar
        open={snack != null}
        autoHideDuration={4000}
        onClose={() => setSnack(null)}
        anchorOrigin={{ vertical: "top", horizontal: "center" }}
      >
        <Alert severity={snack?.severity ?? "success"} variant="filled">
          {snack?.message}
        </Alert>
      </Snackbar>
    </Box>
  );
}

function TeamRosterCard({
  team,
  nameOf,
}: {
  team: Team | null;
  nameOf: (id: string | null | undefined) => string;
}) {
  return (
    <Card sx={{ flex: "1 1 300px" }}>
      <CardContent>
        <Typography variant="overline" color="text.secondary">
          {team?.name ?? "Team"}
        </Typography>
        {!team && (
          <Typography variant="body2" color="text.secondary">
            Loading…
          </Typography>
        )}
        {team && (
          <>
            {team.playerIds.map((id) => (
              <Box key={id} sx={{ display: "flex", gap: 1, alignItems: "center", py: 0.25 }}>
                <Typography variant="body2">{nameOf(id)}</Typography>
                {id === team.captainId && <Chip label="C" size="small" />}
                {id === team.viceCaptainId && <Chip label="VC" size="small" />}
                {id === team.wicketKeeperId && <Chip label="WK" size="small" />}
              </Box>
            ))}
          </>
        )}
      </CardContent>
    </Card>
  );
}
